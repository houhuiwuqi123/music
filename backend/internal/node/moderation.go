package node

import (
	"bufio"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
	"unicode/utf8"

	"github.com/libp2p/go-libp2p/core/crypto"
	"github.com/libp2p/go-libp2p/core/peer"
)

// Plaza moderation without an admin panel. Everything lives in plain files in one directory:
//
//	banned.txt        one peer ID per line (# starts a comment): never shown, never relayed.
//	                  Edit it on the server; it is re-read within ModerationReload, no restart.
//	banned-words.txt  optional, one word per line: announcements whose name contains one are refused.
//	reports.jsonl     every accepted report, one JSON object per line, for the operator to review.
//
// A peer reported by ReportThreshold different users within ReportWindow is hidden automatically
// until ReportWindow has passed since the latest of those reports; banning makes it permanent.

const (
	ReportPrefix      = "auru-report:"
	ReportThreshold   = 3
	ReportWindow      = 24 * time.Hour
	ModerationReload  = 15 * time.Second
	reportsPerHour    = 20 // per reporter
	maxReportBodySize = 4 << 10
)

// ReportReasons are the reasons the apps offer.
var ReportReasons = map[string]bool{"name": true, "avatar": true, "sexual": true, "harassment": true,
	"copyright": true, "spam": true, "other": true}

var (
	errBlocked     = errors.New("peer is blocked on this node")
	errNameBlocked = errors.New("name is not allowed")
)

// ReportBody is the signed part of a report; Reporter must be the signing key's peer ID.
type ReportBody struct {
	V        int    `json:"v"`
	Reporter string `json:"reporter"`
	Target   string `json:"target"`
	Reason   string `json:"reason"`
	Name     string `json:"name,omitempty"`  // what the reporter saw, kept for the operator
	Title    string `json:"title,omitempty"` // the song or file shown for the target
	Note     string `json:"note,omitempty"`
	Time     int64  `json:"time"` // unix milliseconds
}

type Moderation struct {
	avatarMu sync.Mutex
	dir      string

	mu          sync.Mutex
	banned      map[string]bool
	words       []string
	stamps      map[string]time.Time // file → modification time last read
	reports     map[string]map[string]time.Time
	hiddenUntil map[string]time.Time
	sent        map[string][]time.Time // reporter → recent report times
	onHide      func(id string)
}

// NewModeration reads dir (creating it if needed). An empty dir disables the files but keeps
// in-memory report counting.
func NewModeration(dir string) (*Moderation, error) {
	m := &Moderation{dir: dir, banned: map[string]bool{}, stamps: map[string]time.Time{},
		reports: map[string]map[string]time.Time{}, hiddenUntil: map[string]time.Time{}, sent: map[string][]time.Time{}}
	if dir != "" {
		if err := os.MkdirAll(dir, 0o700); err != nil {
			return nil, err
		}
	}
	m.Reload()
	return m, nil
}

// Run re-reads the files periodically until ctx ends.
func (m *Moderation) Run(ctx context.Context) {
	ticker := time.NewTicker(ModerationReload)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			m.Reload()
			m.expireAvatars(time.Now())
		}
	}
}

// Reload picks up edits to banned.txt and banned-words.txt; newly banned peers are removed at once.
func (m *Moderation) Reload() {
	if m.dir == "" {
		return
	}
	var added []string
	if lines, changed := m.readList("banned.txt"); changed {
		next := map[string]bool{}
		for _, line := range lines {
			if _, err := peer.Decode(line); err == nil {
				next[line] = true
			}
		}
		m.mu.Lock()
		for id := range next {
			if !m.banned[id] {
				added = append(added, id)
			}
		}
		m.banned = next
		m.mu.Unlock()
	}
	if lines, changed := m.readList("banned-words.txt"); changed {
		words := make([]string, 0, len(lines))
		for _, line := range lines {
			words = append(words, strings.ToLower(line))
		}
		m.mu.Lock()
		m.words = words
		m.mu.Unlock()
	}
	m.hide(added...)
}

// readList returns the non-empty, non-comment lines of name when it changed since the last read.
func (m *Moderation) readList(name string) ([]string, bool) {
	path := filepath.Join(m.dir, name)
	info, err := os.Stat(path)
	m.mu.Lock()
	last, seen := m.stamps[name]
	m.mu.Unlock()
	if err != nil {
		if seen { // the file was deleted: empty list
			m.mu.Lock()
			delete(m.stamps, name)
			m.mu.Unlock()
			return nil, true
		}
		return nil, false
	}
	if seen && info.ModTime().Equal(last) {
		return nil, false
	}
	file, err := os.Open(path)
	if err != nil {
		return nil, false
	}
	defer file.Close()
	var lines []string
	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := scanner.Text()
		if i := strings.IndexByte(line, '#'); i >= 0 {
			line = line[:i]
		}
		if line = strings.TrimSpace(line); line != "" {
			lines = append(lines, line)
		}
	}
	m.mu.Lock()
	m.stamps[name] = info.ModTime()
	m.mu.Unlock()
	return lines, true
}

// Blocked reports a banned peer, or one hidden by reports.
func (m *Moderation) Blocked(id string, now time.Time) bool {
	if m == nil {
		return false
	}
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.banned[id] || now.Before(m.hiddenUntil[id])
}

// NameAllowed reports whether a display name contains none of the banned words.
func (m *Moderation) NameAllowed(name string) bool {
	if m == nil {
		return true
	}
	lower := strings.ToLower(name)
	m.mu.Lock()
	defer m.mu.Unlock()
	for _, word := range m.words {
		if strings.Contains(lower, word) {
			return false
		}
	}
	return true
}

// Report verifies a signed report, logs it and hides the target once enough different users
// reported it. It returns whether the target is now hidden.
func (m *Moderation) Report(env Envelope, now time.Time) (bool, error) {
	body, err := verifyReport(env, now)
	if err != nil {
		return false, err
	}
	m.mu.Lock()
	recent := m.sent[body.Reporter][:0]
	for _, at := range m.sent[body.Reporter] {
		if now.Sub(at) < time.Hour {
			recent = append(recent, at)
		}
	}
	if len(recent) >= reportsPerHour {
		m.sent[body.Reporter] = recent
		m.mu.Unlock()
		return false, errors.New("too many reports, try again later")
	}
	m.sent[body.Reporter] = append(recent, now)
	byReporter := m.reports[body.Target]
	if byReporter == nil {
		byReporter = map[string]time.Time{}
		m.reports[body.Target] = byReporter
	}
	byReporter[body.Reporter] = now
	var latest time.Time
	count := 0
	for reporter, at := range byReporter {
		if now.Sub(at) >= ReportWindow {
			delete(byReporter, reporter)
			continue
		}
		count++
		if at.After(latest) {
			latest = at
		}
	}
	hidden := count >= ReportThreshold
	newlyHidden := hidden && !now.Before(m.hiddenUntil[body.Target]) && !m.banned[body.Target]
	if hidden {
		m.hiddenUntil[body.Target] = latest.Add(ReportWindow)
	}
	m.mu.Unlock()

	m.appendLog(map[string]any{"at": now.UTC().Format(time.RFC3339), "report": body, "distinctReporters": count, "hidden": hidden})
	if newlyHidden {
		m.hide(body.Target)
	}
	return hidden, nil
}

func (m *Moderation) appendLog(entry any) {
	if m.dir == "" {
		return
	}
	line, err := json.Marshal(entry)
	if err != nil {
		return
	}
	file, err := os.OpenFile(filepath.Join(m.dir, "reports.jsonl"), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return
	}
	defer file.Close()
	_, _ = file.Write(append(line, '\n'))
}

func (m *Moderation) hide(ids ...string) {
	m.mu.Lock()
	onHide := m.onHide
	m.mu.Unlock()
	if onHide == nil {
		return
	}
	for _, id := range ids {
		onHide(id)
	}
}

func verifyReport(env Envelope, now time.Time) (*ReportBody, error) {
	if len(env.Body) > maxReportBodySize {
		return nil, errors.New("report too large")
	}
	rawPub, err := base64.StdEncoding.DecodeString(env.Pub)
	if err != nil {
		return nil, errors.New("invalid public key encoding")
	}
	pub, err := crypto.UnmarshalPublicKey(rawPub)
	if err != nil || pub.Type() != crypto.Ed25519 {
		return nil, errors.New("invalid public key")
	}
	sig, err := base64.StdEncoding.DecodeString(env.Sig)
	if err != nil {
		return nil, errors.New("invalid signature encoding")
	}
	if ok, err := pub.Verify([]byte(ReportPrefix+env.Body), sig); err != nil || !ok {
		return nil, errors.New("bad signature")
	}
	var body ReportBody
	if err := json.Unmarshal([]byte(env.Body), &body); err != nil {
		return nil, errors.New("invalid body")
	}
	id, err := peer.IDFromPublicKey(pub)
	if err != nil || id.String() != body.Reporter {
		return nil, errors.New("reporter does not match key")
	}
	at := time.UnixMilli(body.Time)
	switch {
	case body.V != 1:
		return nil, errors.New("unsupported version")
	case at.Before(now.Add(-5*time.Minute)) || at.After(now.Add(time.Minute)):
		return nil, errors.New("report clock out of range")
	case body.Target == body.Reporter:
		return nil, errors.New("cannot report yourself")
	case !ReportReasons[body.Reason]:
		return nil, errors.New("unknown reason")
	case utf8.RuneCountInString(body.Name) > 40 || utf8.RuneCountInString(body.Title) > 300 || utf8.RuneCountInString(body.Note) > 500:
		return nil, errors.New("report text too long")
	}
	if _, err := peer.Decode(body.Target); err != nil {
		return nil, errors.New("invalid target")
	}
	return &body, nil
}
