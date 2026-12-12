package web

import (
	"context"
	"encoding/json"
	"errors"
	"math/rand/v2"
	"testing"
	"time"

	"github.com/guohuiyuan/music-lib/model"
)

func TestPrecisionRankingIntent(t *testing.T) {
	rows := []nativeClientSong{
		{ID: "1", Source: "qq", Name: "远山 (Live)", Artist: "林海", Album: "巡演", Duration: 206},
		{ID: "2", Source: "qq", Name: "远山 (DJ版)", Artist: "小海", Duration: 198},
		{ID: "3", Source: "qq", Name: "远山", Artist: "大川", Album: "回声", Duration: 194},
		{ID: "4", Source: "qq", Name: "远山", Artist: "林海", Album: "原野", Duration: 203, Extra: "{\"original_artist\":\"林海\",\"alias\":\"Distant Peaks\",\"release_date\":\"2009-05-01\"}"},
		{ID: "5", Source: "qq", Name: "远山 (Cover)", Artist: "小川", Duration: 201},
	}
	for q, want := range map[string]int{"遠山": 3, "原野": 3, "Distant Peaks": 3, "yuanshan": 3, "y s": 3, "yslh": 3, "原山": 3, "远山 大川": 2, "大川 远山": 2, "远山 live": 0, "远山 现场版": 0, "远山 DJ": 1, "远山 翻唱": 4} {
		groups := rankSearch(q, rows, nil)
		if len(groups) != len(rows) || groups[0][0] != want {
			t.Errorf("%q: got %v want row %d", q, groups, want)
		}
	}
}

func TestPrecisionRecordingConflicts(t *testing.T) {
	row := nativeClientSong{ID: "one", Source: "qq", Name: "Track", Artist: "Band", Album: "Record", Duration: 190, Extra: "{\"isrc\":\"GBXYZ2400001\"}"}
	peer := row
	peer.Source = "kuwo"
	peer.ID = "two"
	peer.Extra = "{}"
	restricted := row
	restricted.ID = "three"
	restricted.Source = "netease"
	restricted.Extra = "{\"isrc\":\"GBXYZ2400001\",\"is_playable\":\"false\"}"
	groups := rankSearch("Track", []nativeClientSong{restricted, row, peer}, nil)
	if len(groups) != 1 || len(groups[0]) != 3 || groups[0][0] == 0 {
		t.Fatal(groups)
	}
	for name, change := range map[string]func(*nativeClientSong){
		"cover":    func(s *nativeClientSong) { s.Artist = "Someone Else" },
		"version":  func(s *nativeClientSong) { s.Album = "Record (Live)" },
		"remaster": func(s *nativeClientSong) { s.Album = "Record (Remastered)" },
		"language": func(s *nativeClientSong) { s.Name += " (国语版)" },
		"duration": func(s *nativeClientSong) { s.Duration += 8 },
		"local":    func(s *nativeClientSong) { s.Source = "local" },
		"id":       func(s *nativeClientSong) { s.Extra = "{\"isrc\":\"GBXYZ2400002\"}" },
	} {
		other := row
		other.Source = "kugou"
		change(&other)
		groups := rankSearch("Track", []nativeClientSong{row, peer, other}, nil)
		if len(groups) != 2 {
			t.Errorf("%s %v", name, groups)
		}
		for _, g := range groups {
			if len(g) == 2 && g[0] != 1 && g[1] != 1 {
				t.Errorf("%s: weak peer joined incompatible records", name)
			}
		}
	}
}

func TestPrecisionRejectWrongFallback(t *testing.T) {
	if sameAutomaticRecording(model.Song{Name: "风", Artist: "海", Album: "甲", Duration: 235}, model.Song{Name: "风", Artist: "海", Album: "乙", Duration: 235}) {
		t.Fatal("different album with no recording identifier")
	}
	original := model.Song{Name: "溪水", Artist: "青山", Album: "雪", Source: "qq", ID: "one", Duration: 201}
	payload, _ := json.Marshal(nativeClientSong{Alternatives: []nativeClientSong{
		{Name: "溪水", Artist: "青山", Album: "雪 (Live)", Source: "kuwo", ID: "2", Duration: 201},
		{Name: "溪水", Artist: "青山", Album: "雪", Source: "netease", ID: "3", Duration: 201, Extra: "{\"is_playable\":\"false\"}"},
	}})
	if _, err := resolveSearchAlternatives(context.Background(), original, string(payload)); err == nil {
		t.Fatal("unsafe fallback")
	}
}

func TestPrecisionCancelBlockedSource(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	started, release, done := make(chan struct{}), make(chan struct{}), make(chan error, 1)
	defer close(release)
	go func() {
		_, err := nativeSourceCallContext(ctx, "qq", "search-song", "cancel-precision-test", func() (int, error) {
			close(started)
			<-release
			return 1, nil
		})
		done <- err
	}()
	select {
	case <-started:
	case <-time.After(time.Second):
		t.Fatal("source did not start")
	}
	cancel()
	select {
	case err := <-done:
		if !errors.Is(err, context.Canceled) {
			t.Fatal(err)
		}
	case <-time.After(time.Second):
		t.Fatal("canceled query still waiting")
	}
}

// Changing provider speed, ordering and the number of copies of a competing
// release must not promote it above a credited recording.
func TestPrecisionOrderInvariant(t *testing.T) {
	rng := rand.New(rand.NewPCG(43, 19))
	for _, title := range []string{"Туманы", "Órbita", "木漏れ日", "달빛", "नदियाँ", "الطريق", "สายฝน", "Zërat"} {
		for trial := 0; trial < 25; trial++ {
			studio := nativeClientSong{Name: title, Artist: "Artist B", Album: "Signal", Duration: 214, Source: "qq", ID: "1", Extra: `{"original_artist":"Artist B","isrc":"FRXYZ2200001","release_date":"2022"}`}
			rows := []nativeClientSong{studio}
			speeds := map[string]int{"qq": 8000}
			for _, source := range []string{"kuwo", "apple", "netease", "spotify", "soda", "kugou", "migu"}[:1+rng.IntN(7)] {
				speeds[source] = rng.IntN(40)
				rows = append(rows, nativeClientSong{Source: source, ID: "9", Name: title, Artist: "Artist A", Album: "Echo", Duration: 214, Extra: `{"isrc":"FRXYZ2100002","release_date":"2021","popularity":"100"}`})
			}
			rng.Shuffle(len(rows), func(i, j int) { rows[i], rows[j] = rows[j], rows[i] })
			for query, expected := range map[string]string{title: "Artist B", "Artist A " + title: "Artist A"} {
				g := rankSearch(query, rows, speeds)
				if len(g) != 2 || rows[g[0][0]].Artist != expected {
					t.Fatalf("trial %d %q: %v", trial, query, g)
				}
			}
		}
	}
}

func TestPrecisionWorkAndLanguage(t *testing.T) {
	if recordingText("कल") == recordingText("काल") {
		t.Fatal("vowel marks lost")
	}
	rows := []nativeClientSong{
		{Source: "qq", ID: "a", Name: "Noche", Artist: "A", Album: "Viento", Duration: 210, Extra: `{"iswc":"T-123.456.789-0","release_date":"2021"}`},
		{Source: "kuwo", ID: "b", Name: "Noche", Artist: "B", Album: "Tierra", Duration: 210, Extra: `{"iswc":"T1234567890","original_release_date":"1993"}`},
	}
	for _, v := range []string{"En Vivo", "Ao Vivo", "ライブ", "라이브", "концерт"} {
		live := rows[0]
		live.Name += " (" + v + ")"
		live.ID = "c"
		items := append(rows, live)
		if g := rankSearch("Noche", items, nil); len(g) != 3 || g[0][0] != 1 {
			t.Errorf("work or version mismatch %s: %v", v, g)
		}
		if g := rankSearch("Noche live", items, nil); g[0][0] != 2 {
			t.Errorf("live %s %v", v, g)
		}
	}
}
