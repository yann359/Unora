package web

import (
	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
	"net/url"
	"os"
	"testing"
	"time"
)

func TestNativePublicQRAvailability(t *testing.T) {
	if os.Getenv("UNORA_QR_LIVE") != "1" {
		t.Skip("optional public QR creation only")
	}
	for _, source := range []string{"netease", "kugou", "soda", "bilibili"} {
		t.Run(source, func(t *testing.T) {
			t.Parallel()
			create := core.GetQRLoginCreateFunc(source)
			if create == nil {
				t.Log("no adapter")
				return
			}
			session, err := create()
			if err != nil || session == nil {
				t.Log("unavailable")
				return
			}
			u, err := url.Parse(session.URL)
			if err != nil {
				t.Log("invalid QR")
				return
			}
			t.Logf("host=%q https=%t valid=%t sourceMatch=%t", u.Hostname(), u.Scheme == "https", validNativeQR(session, source), source == session.Source)
		})
	}
}

func TestNativeLoginSessionBoundaries(t *testing.T) {
	for source, host := range qrHosts {
		if !nativeMembership(source, coreQRLoginSources()) {
			t.Fatalf("missing %s", source)
		}
		s := &model.QRLoginSession{Source: source, Key: "fixture", URL: "https://" + host + "/", ExpiresAt: time.Now().Unix() + 90}
		if !validNativeQR(s, source) {
			t.Fatal("valid QR rejected")
		}
		for _, u := range []string{"http://" + host, "https://" + host + ".example.org", "https://example.org@" + host, "https://" + host + ":444"} {
			bad := *s
			bad.URL = u
			if validNativeQR(&bad, source) {
				t.Fatal("unexpected destination")
			}
		}
		s.ExpiresAt = 1
		if validNativeQR(s, source) {
			t.Fatal("expired QR")
		}
		if _, err := nativeLoginQR(source, "unknown", false); err == nil {
			t.Fatal("stale challenge accepted")
		}
	}
	for _, source := range []string{"qq", "qq_wx", "kuwo"} {
		if _, err := nativeLoginQR(source, "", true); err == nil {
			t.Fatal("unapproved channel")
		}
	}
}

func TestNativeLoginDoesNotInstallUnconfirmedCredentials(t *testing.T) {
	old := nativeQRCheck
	original := core.CM.Get("netease")
	t.Cleanup(func() {
		nativeQRCheck = old
		nativeChallenges.Lock()
		delete(nativeChallenges.current, "netease")
		nativeChallenges.Unlock()
	})
	for _, value := range []string{"", "new-fixture"} {
		nativeChallenges.Lock()
		nativeChallenges.current["netease"] = &model.QRLoginSession{Source: "netease", Key: "test", URL: "https://music.163.com/login", ExpiresAt: time.Now().Unix() + 60}
		nativeChallenges.Unlock()
		nativeQRCheck = func(source string) core.QRLoginCheckFunc {
			return func(key string) (*model.QRLoginResult, error) {
				return &model.QRLoginResult{Source: source, Key: key, Status: model.QRLoginStatusSuccess, Cookie: value, Message: "private-response", Extra: map[string]string{"private": "ignored"}}, nil
			}
		}
		out, err := nativeLoginQR("netease", "test", false)
		if value == "" && err == nil {
			t.Fatal("accepted empty session")
		}
		if value != "" {
			r, ok := out.(*model.QRLoginResult)
			if err != nil || !ok || r.Cookie != value || r.Message != "" || r.Extra != nil {
				t.Fatal("unexpected login response")
			}
		}
		if core.CM.Get("netease") != original {
			t.Fatal("poll installed a credential")
		}
		if _, err := nativeLoginQR("netease", "test", false); err == nil {
			t.Fatal("accepted repeated completion")
		}
	}
}
