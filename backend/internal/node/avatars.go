package node

import (
	"bytes"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"image/jpeg"
	"os"
	"path/filepath"
	"strings"
	"time"
)

const AvatarPrefix = "auru-avatar-v2:"
const avatarLifetime = 7 * 24 * time.Hour

var errAvatar = errors.New("invalid or unavailable avatar submission")

type avatarSubmission struct {
	Avatar string `json:"avatar"`
	Time   int64  `json:"time"`
}

// Approval applies only to the signed sender and the exact JPEG. No photo in the public index.
func avatarKey(peer, photo string) string {
	return fmt.Sprintf("%x", sha256.Sum256([]byte(peer+":"+photo)))
}

func (m *Moderation) avatarApproved(peer, photo string) bool {
	if m == nil || m.dir == "" {
		return false
	}
	info, err := os.Stat(filepath.Join(m.dir, "approved", avatarKey(peer, photo)+".ok"))
	return err == nil && info.Mode().IsRegular()
}

func (m *Moderation) ApprovedAvatars() []string {
	keys := []string{}
	if m.dir == "" {
		return keys
	}
	files, _ := os.ReadDir(filepath.Join(m.dir, "approved"))
	for _, f := range files {
		key, ok := strings.CutSuffix(f.Name(), ".ok")
		if _, err := hex.DecodeString(key); ok && len(key) == 64 && err == nil && f.Type().IsRegular() {
			keys = append(keys, key)
		}
	}
	return keys
}

// A private, bounded inbox. No HTTP operation can grant approval or read pending images.
func (m *Moderation) QueueAvatar(env Envelope, now time.Time) error {
	id, err := signedPeer(env, AvatarPrefix)
	if err != nil || m.dir == "" || m.Blocked(id, now) {
		return errAvatar
	}
	var req avatarSubmission
	if json.Unmarshal([]byte(env.Body), &req) != nil || req.Time < now.Add(-5*time.Minute).UnixMilli() || req.Time > now.Add(time.Minute).UnixMilli() {
		return errAvatar
	}
	raw, err := base64.StdEncoding.DecodeString(req.Avatar)
	if err != nil || len(raw) > 32768 || base64.StdEncoding.EncodeToString(raw) != req.Avatar {
		return errAvatar
	}
	cfg, err := jpeg.DecodeConfig(bytes.NewReader(raw))
	if err != nil || cfg.Width != 96 || cfg.Height != 96 {
		return errAvatar
	}
	m.avatarMu.Lock()
	defer m.avatarMu.Unlock()
	if m.avatarApproved(id, req.Avatar) {
		return nil
	}
	dir := filepath.Join(m.dir, "pending")
	if err = os.MkdirAll(dir, 0700); err != nil {
		return err
	}
	files, err := os.ReadDir(dir)
	if err != nil {
		return err
	}
	name := id + "-" + avatarKey(id, req.Avatar) + ".jpg"
	for _, f := range files {
		if f.Name() == name {
			return nil
		}
		if strings.HasPrefix(f.Name(), id+"-") {
			return errAvatar
		}
	}
	if len(files) >= 512 {
		return errAvatar
	}
	// Re-encode the review copy to strip metadata and embedded payloads.
	img, err := jpeg.Decode(bytes.NewReader(raw))
	if err != nil {
		return err
	}
	f, err := os.CreateTemp(dir, ".upload-")
	if err != nil {
		return err
	}
	defer os.Remove(f.Name())
	err = jpeg.Encode(f, img, nil)
	if closeErr := f.Close(); err != nil || closeErr != nil {
		return errAvatar
	}
	return os.Rename(f.Name(), filepath.Join(dir, name))
}

func (m *Moderation) expireAvatars(now time.Time) {
	if m.dir == "" {
		return
	}
	m.avatarMu.Lock()
	defer m.avatarMu.Unlock()
	dir := filepath.Join(m.dir, "pending")
	files, _ := os.ReadDir(dir)
	for _, f := range files {
		if info, err := f.Info(); err == nil && info.Mode().IsRegular() && now.Sub(info.ModTime()) > avatarLifetime && (strings.HasSuffix(f.Name(), ".jpg") || strings.HasPrefix(f.Name(), ".upload-")) {
			os.Remove(filepath.Join(dir, f.Name()))
		}
	}
}
