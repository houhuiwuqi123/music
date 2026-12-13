package node

import (
	"bytes"
	"encoding/base64"
	"image"
	"image/jpeg"
	"os"
	"path/filepath"
	"testing"
	"time"
)

func TestAvatarApproval(t *testing.T) {
	dir := t.TempDir()
	m, err := NewModeration(dir)
	if err != nil {
		t.Fatal(err)
	}
	now := time.Now()
	k := newTestKey(t)
	p := NewPlaza()
	p.SetModeration(m)
	var buf bytes.Buffer
	if err := jpeg.Encode(&buf, image.NewGray(image.Rect(0, 0, 96, 96)), nil); err != nil {
		t.Fatal(err)
	}
	photo := base64.StdEncoding.EncodeToString(buf.Bytes())
	req := avatarSubmission{photo, now.UnixMilli()}
	for _, bad := range []Envelope{k.sign(SignaturePrefix, req), k.sign(AvatarPrefix, avatarSubmission{"bad", req.Time}), k.sign(AvatarPrefix, avatarSubmission{photo, now.Add(-time.Hour).UnixMilli()})} {
		if m.QueueAvatar(bad, now) == nil {
			t.Fatal("invalid request accepted")
		}
	}
	env := k.sign(AvatarPrefix, req)
	for i := 0; i < 2; i++ {
		if err := m.QueueAvatar(env, now); err != nil {
			t.Fatal(err)
		}
	}
	files, _ := os.ReadDir(filepath.Join(dir, "pending"))
	if len(files) != 1 || len(m.ApprovedAvatars()) > 0 {
		t.Fatal("unexpected queue state")
	}
	body, err := VerifyEnvelope(k.announce("listener", now), now)
	if err != nil {
		t.Fatal(err)
	}
	body.Client = "ios-v2"
	body.Avatar = photo
	post := k.sign(SignaturePrefix, body)
	if _, err = p.Check(post, now); !IsBlocked(err) {
		t.Fatal("unreviewed avatar accepted")
	}
	key := avatarKey(k.id, photo)
	if err = os.Mkdir(filepath.Join(dir, "approved"), 0700); err != nil {
		t.Fatal(err)
	}
	marker := filepath.Join(dir, "approved", key+".ok")
	if err = os.WriteFile(marker, nil, 0600); err != nil {
		t.Fatal(err)
	}
	if _, err = p.Check(post, now); err != nil {
		t.Fatal(err)
	}
	if m.avatarApproved(newTestKey(t).id, photo) || m.avatarApproved(k.id, photo+"A") {
		t.Fatal("approval transferred")
	}
	if got := m.ApprovedAvatars(); len(got) != 1 || got[0] != key {
		t.Fatal("wrong digest")
	}
	if err = os.Remove(marker); err != nil {
		t.Fatal(err)
	}
	if _, err = p.Check(post, now); !IsBlocked(err) {
		t.Fatal("revocation failed")
	}
	m.expireAvatars(now.Add(8 * 24 * time.Hour))
	if entries, _ := os.ReadDir(filepath.Join(dir, "pending")); len(entries) > 0 {
		t.Fatal("expired photo kept")
	}
}
