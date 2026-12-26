package web

import (
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

func TestRecoveryFiltersEveryRoute(t *testing.T) {
	original := model.Song{ID: "p0", Source: "netease", Name: "Fixture", Artist: "CI", Duration: 180, Album: "One"}
	candidate := func(source, id string) model.Song { s := original; s.Source = source; s.ID = id; return s }
	oldSearch, oldResolve, oldHTTP := nativeSwitchSearch, nativePreparePlaybackSource, nativeSwitchHTTP
	key := original.Source + "\x00" + original.ID
	t.Cleanup(func() {
		nativeSwitchSearch, nativePreparePlaybackSource, nativeSwitchHTTP = oldSearch, oldResolve, oldHTTP
		playbackMappings.Lock()
		delete(playbackMappings.values, key)
		playbackMappings.Unlock()
	})
	var denied atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Range") != "bytes=0-511" || r.Header.Get("Cookie") != "" {
			t.Error("unsafe probe")
		}
		if r.URL.Path == "/expired" {
			w.WriteHeader(403)
			return
		}
		w.Header().Set("Content-Range", "bytes 0-511/1024")
		w.WriteHeader(206)
		io.WriteString(w, "ID3"+strings.Repeat("x", 509))
	}))
	defer server.Close()
	target, _ := url.Parse(server.URL)
	nativeSwitchHTTP = &http.Client{Transport: playbackTestTransport(func(r *http.Request) (*http.Response, error) {
		r = r.Clone(r.Context())
		r.URL.Scheme = target.Scheme
		r.URL.Host = target.Host
		return http.DefaultTransport.RoundTrip(r)
	})}
	nativeSwitchSearch = func(src string) core.SearchFunc {
		return func(string) ([]model.Song, error) {
			if src != "kuwo" {
				denied.Add(1)
				return nil, nil
			}
			return []model.Song{candidate("kuwo", "good")}, nil
		}
	}
	nativePreparePlaybackSource = func(s *model.Song) (string, string, error) {
		if s.Source != "kuwo" || s.ID == "failed" {
			denied.Add(1)
		}
		return "https://media.invalid/" + s.ID, "", nil
	}
	for _, tc := range []string{"alternatives", "mapping", "search", "expired", "empty", "direct", "preview", "failedID", "disabledMapping"} {
		t.Run(tc, func(t *testing.T) {
			denied.Store(0)
			p := map[string]any{"id": "p0", "source": "netease", "name": "Fixture", "artist": "CI", "album": "One", "duration": 180, "allowed_sources": []string{"kuwo"}, "failed_recordings": []string{"kuwo:failed"}}
			playbackMappings.Lock()
			delete(playbackMappings.values, key)
			switch tc {
			case "alternatives":
				p["alternatives"] = []model.Song{candidate("qq", "disabled"), candidate("kuwo", "failed"), candidate("kuwo", "good")}
			case "preview":
				p["source"] = "apple"
				p["allowed_sources"] = []string{"apple", "kuwo"}
				p["alternatives"] = []model.Song{candidate("kuwo", "good")}
			case "failedID":
				p["alternatives"] = []model.Song{candidate("kuwo", "failed"), candidate("kuwo", "good")}
			case "disabledMapping":
				playbackMappings.values[key] = playbackMapping{candidate("kuwo", "failed"), time.Now().Add(time.Minute)}
			case "expired":
				p["alternatives"] = []model.Song{candidate("kuwo", "expired"), candidate("kuwo", "good")}
			case "mapping":
				playbackMappings.values[key] = playbackMapping{candidate("qq", "disabled"), time.Now().Add(time.Minute)}
			case "empty":
				p["allowed_sources"] = []string{}
			}
			playbackMappings.Unlock()
			raw, _ := json.Marshal(p)
			data, err := NativePlaybackAsset(string(raw), tc != "direct" && tc != "preview")
			if tc == "direct" || tc == "empty" {
				if err == nil {
					t.Error("disallowed result")
				}
			} else {
				var out nativeAsset
				if err != nil || json.Unmarshal([]byte(data), &out) != nil || out.Source != "kuwo" || out.ID != "good" {
					t.Errorf("unexpected result %s:%s, %v", out.Source, out.ID, err)
				}
			}
			if n := denied.Load(); n > 0 {
				t.Errorf("%d disabled or failed requests", n)
			}
		})
	}
}

func TestPlaybackFailureSanitizesProviderErrors(t *testing.T) {
	for input, want := range map[string]string{"Spotify API HTTP 401": "authorization", "playback: unavailable in this catalog": "permission", "HTTP 503": "service", "playback: no authorized matching recording": "noMatch", "https://invalid.example/test?foo=bar": "resolution"} {
		if got := NativePlaybackError(errors.New(input)); got != want {
			t.Fatalf("unexpected category: %s", got)
		}
	}
}
