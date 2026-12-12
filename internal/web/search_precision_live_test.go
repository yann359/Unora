package web

import (
	"context"
	"encoding/json"
	"os"
	"testing"
	"time"
)

// The audit is opt-in. No cookies, URLs, audio or full response bodies are saved.
func TestSearchPrecisionLive(t *testing.T) {
	if os.Getenv("UNORA_PRECISION_LIVE") != "1" {
		t.Skip("set UNORA_PRECISION_LIVE=1 to sample public catalogs")
	}
	sampleCatalog(t, []string{"晴天", "七里香", "稻香", "起风了", "海阔天空", "后来", "Shape of You", "Blinding Lights", "Someone Like You", "qing tian", "q l x", "晴天 Live", "周杰伦 晴天", "稻乡", "海闊天空", "Shape of You Cover", "晴天 DJ"}, 9)
}

// Held-out titles are test inputs only, never aliases or ranker features.
func TestSearchPrecisionSample(t *testing.T) {
	if os.Getenv("UNORA_PRECISION_LIVE") != "1" {
		t.Skip("opt-in catalog sample")
	}
	sampleCatalog(t, []string{"夜に駆ける", "Papaoutai", "봄날", "La Tortura", "Starálfur"}, 5)
}

func sampleCatalog(t *testing.T, queries []string, probeCount int) {
	initCollectionDBForTest(t)
	for index, q := range queries {
		started := time.Now()
		sources := []string{"apple", "kugou", "kuwo", "qq", "netease", "spotify", "fivesing", "soda"}
		type part struct {
			source string
			rows   []nativeClientSong
			ms     int
		}
		ch := make(chan part, len(sources))
		jobs := make(chan string, len(sources))
		for _, s := range sources {
			jobs <- s
		}
		close(jobs)
		for range 3 {
			go func() {
				for s := range jobs {
					begin := time.Now()
					arg, _ := json.Marshal(map[string]any{"q": q, "sources": []string{s}, "aggregation": "deferred"})
					var params map[string]json.RawMessage
					json.Unmarshal(arg, &params)
					r, _ := nativeSearch(params)
					ch <- part{s, r.Songs, int(time.Since(begin).Milliseconds())}
				}
			}()
		}
		var rows []nativeClientSong
		var first int64
		latency := map[string]int{}
		for range sources {
			p := <-ch
			latency[p.source] = p.ms
			if len(p.rows) > 0 && len(rows) == 0 {
				first = time.Since(started).Milliseconds()
			}
			rows = append(rows, p.rows...)
		}
		begin := time.Now()
		ranked := rankSearch(q, rows, latency)
		if len(ranked) == 0 {
			t.Logf("query=%q empty", q)
			continue
		}
		elapsed := time.Since(started).Milliseconds()
		rankMS := time.Since(begin).Microseconds()
		best := rows[ranked[0][0]]
		bestBytes, _ := json.Marshal(best)
		song, err := decodeNativeSong(string(bestBytes))
		prefix := "unavailable"
		if err == nil && index < probeCount {
			ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
			if _, err := resolveAndProbe(ctx, *song); err == nil {
				prefix = "audio"
				if best.Source == "apple" || best.Source == "spotify" {
					prefix = "preview"
				}
			}
			cancel()
			if prefix == "unavailable" && len(ranked[0]) > 1 {
				for _, i := range ranked[0][1:] {
					best.Alternatives = append(best.Alternatives, rows[i])
				}
				payload, _ := json.Marshal(best)
				if _, err := resolveSearchAlternatives(context.Background(), *song, string(payload)); err == nil {
					prefix = "alternate"
				}
			}
			if prefix == "unavailable" {
				ctx, stop := context.WithTimeout(context.Background(), 14*time.Second)
				if asset, err := resolveNativeFallback(ctx, *song); err == nil {
					prefix = "fallback"
					if asset.Source == "apple" || asset.Source == "spotify" {
						prefix = "preview"
					}
				}
				stop()
			}
		} else if index >= probeCount {
			prefix = "not-tested"
		}
		t.Logf("query=%q top=%s / %s / %s / %ds source=%s raw=%d grouped=%d first=%d total=%d rank_us=%d probe=%s", q, best.Name, best.Artist, best.Album, best.Duration, best.Source, len(rows), len(ranked), first, elapsed, rankMS, prefix)
		for _, g := range ranked[1:min(4, len(ranked))] {
			s := rows[g[0]]
			t.Logf(" next %s / %s / %s / %ds (%s) group=%d", s.Name, s.Artist, s.Album, s.Duration, s.Source, len(g))
		}
	}
}
