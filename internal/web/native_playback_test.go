package web

import (
	"context"
	"errors"
	"io"
	"net/http"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

func TestDecodeNativeSongExtra(t *testing.T) {
	for _, raw := range []string{
		`{"id":"123","source":"netease","duration":180,"extra":{"quality":"lossless"}}`,
		`{"id":"123","source":"netease","duration":180,"extra":"{\"quality\":\"lossless\"}"}`,
	} {
		song, err := decodeNativeSong(raw)
		if err != nil {
			t.Fatal(err)
		}
		if song.ID != "123" || song.Duration != 180 || song.Extra["quality"] != "lossless" {
			t.Fatalf("source metadata lost: %#v", song)
		}
	}
}

func TestNativePlaybackRejectsIncompleteInput(t *testing.T) {
	for _, raw := range []string{`{}`, `{"id":"1"}`, `{"source":"qq"}`, `{`, `{"id":"1","source":"qq","extra":42}`} {
		if _, err := decodeNativeSong(raw); err == nil {
			t.Fatalf("accepted invalid input %s", raw)
		}
	}
}

func TestNativeSongPreservesAlbumAndAuthorizationMetadata(t *testing.T) {
	song, err := decodeNativeSong(`{"id":"one","source":"qq","album_id":"album","link":"https://example.com/one","is_vip":true}`)
	if err != nil {
		t.Fatal(err)
	}
	if song.AlbumID != "album" || song.Link != "https://example.com/one" || !song.IsVIP {
		t.Fatalf("metadata lost: %#v", song)
	}
}

func TestNativePlaybackRejectsLocalTraversal(t *testing.T) {
	// Local IDs must go through the original library's path validation.
	if _, err := NativePlaybackAsset(`{"id":"Li4vc2VjcmV0Lm1wMw","source":"local"}`, false); err == nil {
		t.Fatal("accepted local path traversal")
	}
}

func TestPlaybackResolveCancellationDoesNotWaitForLegacyIO(t *testing.T) {
	previous := nativePreparePlaybackSource
	t.Cleanup(func() { nativePreparePlaybackSource = previous })
	started, release := make(chan struct{}), make(chan struct{})
	exited := make(chan struct{})
	nativePreparePlaybackSource = func(song *model.Song) (string, string, error) {
		close(started)
		<-release
		close(exited)
		return "", "", errors.New("fixture offline")
	}
	defer func() {
		close(release)
		<-exited
	}()
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	result := make(chan error, 1)
	go func() {
		_, err := NativePlaybackAssetContext(ctx, `{"source":"netease","id":"cancel-fixture"}`, false)
		result <- err
	}()
	<-started
	cancel()
	select {
	case err := <-result:
		if !errors.Is(err, context.Canceled) {
			t.Fatalf("expected canceled playback, got %v", err)
		}
	case <-time.After(time.Second):
		t.Fatal("playback cancellation waited for a blocked provider")
	}
}

func TestGarethGlassRecordingIdentity(t *testing.T) {
	studio := model.Song{ID: "6769327013", Source: "apple", Name: "玻璃", Artist: "Gareth.T",
		Album: "玻璃 - Single", Duration: 185, Extra: map[string]string{"isrc": "HKI492650215"}}
	for _, test := range []struct {
		label, title, artist, album, isrc, mbid string
		duration                                int
		want                                    bool
	}{
		{"compatible catalog", "玻璃", "GARETH．T", "玻璃", "", "", 185, true},
		{"demo", "玻璃 (Demo)", "Gareth.T", "玻璃", "", "", 185, false},
		{"live", "玻璃", "Gareth.T", "现场演唱会", "", "", 185, false},
		{"cover", "玻璃", "Other Artist", "玻璃", "", "", 185, false},
		{"different language", "玻璃（国语版）", "Gareth.T", "玻璃", "", "", 185, false},
		{"distinct ISRC", "玻璃", "Gareth.T", "玻璃", "HKI492650216", "", 185, false},
		{"same ISRC localized", "Glass", "Gareth Tong", "Glass", "hk-i49-26-50215", "", 185, true},
		{"missing duration", "玻璃", "Gareth.T", "玻璃", "", "", 0, false},
	} {
		t.Run(test.label, func(t *testing.T) {
			candidate := model.Song{Name: test.title, Artist: test.artist, Album: test.album, Duration: test.duration,
				Extra: map[string]string{"isrc": test.isrc, "mb_recording_id": test.mbid}}
			if got := sameAutomaticRecording(studio, candidate); got != test.want {
				t.Fatalf("match = %t, want %t", got, test.want)
			}
		})
	}
	studio.Extra = map[string]string{"mb_recording_id": "12345678-1234-1234-1234-123456789abc"}
	candidate := model.Song{Name: "Glass", Artist: "Gareth Tong", Duration: 185, Extra: studio.Extra}
	if got := scoreRecording(identifyRecording(studio), identifyRecording(candidate)); got != 1.3 {
		t.Fatalf("recording ID score = %v", got)
	}
}

type playbackTestTransport func(*http.Request) (*http.Response, error)

func (f playbackTestTransport) RoundTrip(req *http.Request) (*http.Response, error) { return f(req) }

func TestGlassFallbackUsesActualAudioAndReturnsResolvedRecording(t *testing.T) {
	previousSearch, previousResolve, previousHTTP := nativeSwitchSearch, nativePreparePlaybackSource, nativeSwitchHTTP
	t.Cleanup(func() {
		nativeSwitchSearch, nativePreparePlaybackSource, nativeSwitchHTTP = previousSearch, previousResolve, previousHTTP
	})
	original := model.Song{ID: "glass-regression", Source: "netease", Name: "玻璃", Artist: "Gareth.T", Album: "玻璃", Duration: 185}
	t.Cleanup(func() {
		playbackMappings.Lock()
		delete(playbackMappings.values, original.Source+"\x00"+original.ID)
		playbackMappings.Unlock()
	})
	var completeAvailable atomic.Bool
	nativeSwitchSearch = func(source string) core.SearchFunc {
		return func(query string) ([]model.Song, error) {
			switch source {
			case "kugou":
				candidate := original
				candidate.ID = "glass-kugou-fixture"
				return []model.Song{candidate}, nil
			case "apple":
				candidate := original
				candidate.ID = "6769327013"
				return []model.Song{candidate}, nil
			case "kuwo":
				if completeAvailable.Load() {
					candidate := original
					candidate.ID = "glass-kuwo-fixture"
					return []model.Song{candidate}, nil
				}
			}
			return nil, nil
		}
	}
	var calls atomic.Int32
	nativePreparePlaybackSource = func(song *model.Song) (string, string, error) {
		calls.Add(1)
		switch song.Source {
		case "kugou":
			return "https://audio.example.invalid/denied", "", nil
		case "apple":
			return "https://audio.example.invalid/preview", "", nil
		case "kuwo":
			return "https://audio.example.invalid/complete", "", nil
		}
		return "", "", errors.New("unavailable")
	}
	nativeSwitchHTTP = &http.Client{Transport: playbackTestTransport(func(req *http.Request) (*http.Response, error) {
		if req.Header.Get("Range") != "bytes=0-511" || req.Header.Get("Cookie") != "" {
			t.Error("unexpected playback request headers")
		}
		if req.URL.Path == "/denied" {
			if completeAvailable.Load() {
				<-req.Context().Done()
				return nil, req.Context().Err()
			}
			return &http.Response{StatusCode: 200, Header: http.Header{"Content-Type": {"text/html"}}, Body: io.NopCloser(strings.NewReader("<html>Denied</html>"))}, nil
		}
		return &http.Response{StatusCode: 206, Body: io.NopCloser(strings.NewReader("ID3 audio fixture"))}, nil
	})}
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	got, err := resolveNativeFallback(ctx, original)
	if err != nil || got.Source != "apple" || got.Song.ID != "6769327013" || calls.Load() != 2 {
		t.Fatalf("resolved=%+v calls=%d error=%v", got, calls.Load(), err)
	}
	completeAvailable.Store(true)
	start := time.Now()
	got, err = resolveNativeFallback(ctx, original)
	if err != nil || got.Source != "kuwo" || time.Since(start) >= 3*time.Second {
		t.Fatalf("slow source masked working alternative: source=%q elapsed=%v error=%v", got.Source, time.Since(start), err)
	}
}
