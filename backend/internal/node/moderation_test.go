package node

import (
	"crypto/ed25519"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/libp2p/go-libp2p/core/crypto"
	"github.com/libp2p/go-libp2p/core/peer"
)

type testKey struct {
	priv ed25519.PrivateKey
	pub  string
	id   string
}

func newTestKey(t *testing.T) testKey {
	t.Helper()
	_, priv, _ := ed25519.GenerateKey(rand.Reader)
	pub, err := crypto.UnmarshalEd25519PublicKey(priv.Public().(ed25519.PublicKey))
	if err != nil {
		t.Fatal(err)
	}
	raw, _ := crypto.MarshalPublicKey(pub)
	id, _ := peer.IDFromPublicKey(pub)
	return testKey{priv: priv, pub: base64.StdEncoding.EncodeToString(raw), id: id.String()}
}

func (k testKey) sign(prefix string, body any) Envelope {
	text, _ := json.Marshal(body)
	sig := ed25519.Sign(k.priv, append([]byte(prefix), text...))
	return Envelope{Body: string(text), Sig: base64.StdEncoding.EncodeToString(sig), Pub: k.pub}
}

func (k testKey) announce(name string, now time.Time) Envelope {
	return k.sign(SignaturePrefix, PlazaBody{V: 1, PeerID: k.id, Name: name, Seq: now.UnixMilli(),
		Via: []string{"/ip4/1.2.3.4/tcp/4001/p2p/12D3KooWA4Xop1JaT3MHxwYMkCepYsv4iPVopMXwCz5iHYdBfeSB"}})
}

func report(reporter testKey, target string, now time.Time) Envelope {
	return reporter.sign(ReportPrefix, ReportBody{V: 1, Reporter: reporter.id, Target: target, Reason: "harassment", Time: now.UnixMilli()})
}

func TestReportsHideAfterThreshold(t *testing.T) {
	dir := t.TempDir()
	mod, err := NewModeration(dir)
	if err != nil {
		t.Fatal(err)
	}
	plaza := NewPlaza()
	plaza.SetModeration(mod)
	now := time.Now()
	target := newTestKey(t)
	env := target.announce("abuser", now)
	body, err := plaza.Check(env, now)
	if err != nil {
		t.Fatal(err)
	}
	plaza.Apply(env, body, now)
	events := plaza.Subscribe()

	first := newTestKey(t)
	for i := 0; i < 2; i++ { // the same reporter twice counts once
		if hidden, err := mod.Report(report(first, target.id, now), now); err != nil || hidden {
			t.Fatalf("report %d: hidden=%v err=%v", i, hidden, err)
		}
	}
	if hidden, _ := mod.Report(report(newTestKey(t), target.id, now), now); hidden {
		t.Fatal("hidden after two distinct reporters")
	}
	if hidden, err := mod.Report(report(newTestKey(t), target.id, now), now); err != nil || !hidden {
		t.Fatalf("third reporter: hidden=%v err=%v", hidden, err)
	}
	select {
	case event := <-events:
		if event.Removed != target.id {
			t.Fatalf("event %+v", event)
		}
	case <-time.After(time.Second):
		t.Fatal("no removal event")
	}
	if len(plaza.Entries()) != 0 {
		t.Fatal("hidden peer still listed")
	}
	if _, err := plaza.Check(target.announce("abuser", now.Add(time.Second)), now.Add(time.Second)); !IsBlocked(err) {
		t.Fatalf("announcement while hidden: %v", err)
	}
	if mod.Blocked(target.id, now.Add(ReportWindow+time.Second)) {
		t.Fatal("still hidden after the report window")
	}
	log, _ := os.ReadFile(filepath.Join(dir, "reports.jsonl"))
	if strings.Count(string(log), "\n") != 4 {
		t.Fatalf("reports.jsonl:\n%s", log)
	}
}

func TestReportValidation(t *testing.T) {
	mod, _ := NewModeration("")
	now := time.Now()
	reporter, target := newTestKey(t), newTestKey(t)
	if _, err := mod.Report(report(reporter, reporter.id, now), now); err == nil {
		t.Fatal("self report accepted")
	}
	stale := report(reporter, target.id, now.Add(-10*time.Minute))
	if _, err := mod.Report(stale, now); err == nil {
		t.Fatal("old report accepted")
	}
	forged := report(reporter, target.id, now)
	forged.Pub = target.pub
	if _, err := mod.Report(forged, now); err == nil {
		t.Fatal("forged report accepted")
	}
	for i := 0; i < reportsPerHour; i++ {
		if _, err := mod.Report(report(reporter, newTestKey(t).id, now), now); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := mod.Report(report(reporter, target.id, now), now); err == nil {
		t.Fatal("rate limit not applied")
	}
}

func TestBanFileAndWords(t *testing.T) {
	dir := t.TempDir()
	mod, _ := NewModeration(dir)
	plaza := NewPlaza()
	plaza.SetModeration(mod)
	now := time.Now()
	user := newTestKey(t)
	env := user.announce("fine name", now)
	body, err := plaza.Check(env, now)
	if err != nil {
		t.Fatal(err)
	}
	plaza.Apply(env, body, now)

	if err := os.WriteFile(filepath.Join(dir, "banned.txt"), []byte("# spam\n"+user.id+"  # 2026-11-30\nnot-a-peer\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	mod.Reload()
	if len(plaza.Entries()) != 0 {
		t.Fatal("banned peer still listed")
	}
	if _, err := plaza.Check(user.announce("fine name", now.Add(time.Second)), now.Add(time.Second)); !IsBlocked(err) {
		t.Fatalf("banned announcement: %v", err)
	}

	other := newTestKey(t)
	_ = os.WriteFile(filepath.Join(dir, "banned-words.txt"), []byte("BadWord\n"), 0o600)
	mod.Reload()
	if _, err := plaza.Check(other.announce("my badword name", now), now); !IsBlocked(err) {
		t.Fatalf("banned word accepted: %v", err)
	}
	if _, err := plaza.Check(other.announce("ok", now), now); err != nil {
		t.Fatal(err)
	}
}
