package web

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"sort"
	"strings"
	"sync"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

type playbackCandidate struct {
	song  model.Song
	score float64
}

type playbackMapping struct {
	song    model.Song
	expires time.Time
}

var playbackMappings = struct {
	sync.Mutex
	values map[string]playbackMapping
}{values: make(map[string]playbackMapping)}

func resolveNativeFallback(ctx context.Context, original model.Song) (nativeAsset, error) {
	return (playbackPolicy{}).fallback(ctx, original)
}

func (p playbackPolicy) fallback(ctx context.Context, original model.Song) (nativeAsset, error) {
	key := original.Source + "\x00" + original.ID
	identity := identifyRecording(original)
	playbackMappings.Lock()
	mapped := playbackMappings.values[key]
	playbackMappings.Unlock()
	if time.Now().Before(mapped.expires) && p.eligible(mapped.song) && sameSearchRecording(identity, identifyRecording(mapped.song)) {
		attempt, stop := context.WithTimeout(ctx, 3*time.Second)
		asset, err := resolveAndProbe(attempt, mapped.song)
		stop()
		if err == nil {
			return asset, nil
		}
		p.Failed = append(p.Failed, mapped.song.Source+":"+mapped.song.ID)
		if ctx.Err() != nil {
			return nativeAsset{}, ctx.Err()
		}
		playbackMappings.Lock()
		if playbackMappings.values[key].expires == mapped.expires {
			delete(playbackMappings.values, key)
		}
		playbackMappings.Unlock()
	}

	searchCtx, stopSearching := context.WithTimeout(ctx, 6*time.Second)
	defer stopSearching()
	sources := switchCandidateSources(original.Source, "")
	if original.Source != "apple" {
		sources = append([]string{"apple"}, sources...)
	}
	if original.Source != "soda" && core.GetSearchFunc("soda") != nil {
		sources = append(sources, "soda")
	}
	enabled := make([]string, 0, len(sources))
	for _, source := range sources {
		if p.permits(source) {
			enabled = append(enabled, source)
		}
	}
	sources = enabled
	jobs := make(chan string, len(sources))
	parts := make(chan []playbackCandidate, len(sources))
	for _, source := range sources {
		jobs <- source
	}
	close(jobs)
	for range min(4, len(sources)) {
		go func() {
			for source := range jobs {
				parts <- p.searchCandidates(searchCtx, original, identity, source)
			}
		}()
	}
	var candidates []playbackCandidate
	for range sources {
		// Each worker returns on the shared deadline, including when its
		// legacy provider continues in the bounded pool.
		candidates = append(candidates, (<-parts)...)
	}
	sort.SliceStable(candidates, func(i, j int) bool {
		a, b := candidates[i], candidates[j]
		if a.score != b.score {
			return a.score > b.score
		}
		if a.song.Source != b.song.Source {
			return a.song.Source < b.song.Source
		}
		return a.song.ID < b.song.ID
	})
	var previews, complete []playbackCandidate
	for _, candidate := range candidates {
		if candidate.song.Source == "apple" || candidate.song.Source == "spotify" {
			if candidate.score >= 1 {
				previews = append(previews, candidate)
			}
		} else {
			complete = append(complete, candidate)
		}
	}
	candidates = complete
	fullCtx, stopFull := context.WithTimeout(ctx, 6*time.Second)
	defer stopFull()
	// Try the strongest alternatives in pairs. A slow provider cannot mask
	// another verified stream from the same scheduling batch.
	for start := 0; start < min(len(candidates), 6) && fullCtx.Err() == nil; start += 2 {
		batch := candidates[start:min(start+2, len(candidates))]
		attempt, stop := context.WithTimeout(fullCtx, 3*time.Second)
		type result struct {
			asset  nativeAsset
			err    error
			choice playbackCandidate
		}
		results := make(chan result, len(batch))
		for _, choice := range batch {
			go func() { asset, err := resolveAndProbe(attempt, choice.song); results <- result{asset, err, choice} }()
		}
		for received := 1; received <= len(batch); received++ {
			outcome := <-results
			if outcome.err != nil || ctx.Err() != nil {
				continue
			}
			if outcome.choice.score >= 1.1 {
				mappedSong := outcome.choice.song
				mappedSong.URL = "" // Always resolve new media when reusing identity.
				playbackMappings.Lock()
				if len(playbackMappings.values) >= 256 {
					clear(playbackMappings.values)
				}
				playbackMappings.values[key] = playbackMapping{mappedSong, time.Now().Add(30 * time.Minute)}
				playbackMappings.Unlock()
			}
			// Cancel the other probe before returning. The provider call pool
			// may still own legacy I/O, but no sibling may start another HTTP
			// probe or publish a result in the next playback request.
			stop()
			for ; received < len(batch); received++ {
				<-results
			}
			return outcome.asset, nil
		}
		stop()
	}
	// A catalog preview is a separate capability. The Swift player labels it
	// and disables full-recording lyric sync for its unknown excerpt offset.
	for _, candidate := range previews[:min(1, len(previews))] {
		asset, err := resolveAndProbe(ctx, candidate.song)
		if err == nil {
			return asset, nil
		}
	}
	if err := ctx.Err(); err != nil {
		return nativeAsset{}, err
	}
	return nativeAsset{}, errors.New("playback: no authorized matching recording")
}

func (p playbackPolicy) searchCandidates(ctx context.Context, original model.Song, identity recordingIdentity, source string) []playbackCandidate {
	query := core.NormalizeSearchQuery(original.Name + " " + original.Artist)
	title := core.NormalizeSearchQuery(original.Name)
	var part []playbackCandidate
	for i, keyword := range []string{query, title} {
		if ctx.Err() != nil || keyword == "" || (i == 1 && (title == query || len(part) > 0)) {
			break
		}
		search := nativeSwitchSearch
		songs, _ := boundedSourceCallContext(ctx, source, "recording-search", keyword, func() ([]model.Song, error) {
			if err := ctx.Err(); err != nil {
				return nil, err
			}
			fn := search(source)
			if fn == nil {
				return nil, nil
			}
			return fn(keyword)
		})
		seen := make(map[string]bool)
		for _, song := range songs[:min(25, len(songs))] {
			song.Source = source
			if seen[song.ID] || !p.eligible(song) {
				continue
			}
			seen[song.ID] = true
			candidate := identifyRecording(song)
			if !sameSearchRecording(identity, candidate) {
				continue
			}
			if score := scoreRecording(identity, candidate); score > 0 {
				part = append(part, playbackCandidate{song, score})
			}
		}
	}
	sort.SliceStable(part, func(i, j int) bool { return part[i].score > part[j].score })
	if len(part) > 1 && part[0].score < 1.3 && part[0].score == part[1].score {
		return nil
	}
	return part[:min(2, len(part))]
}

func resolveAndProbe(ctx context.Context, song model.Song) (nativeAsset, error) {
	asset, err := resolveNativeAsset(ctx, song)
	if err != nil {
		return nativeAsset{}, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, asset.URL, nil)
	if err != nil {
		return nativeAsset{}, err
	}
	for name, value := range asset.Headers {
		req.Header.Set(name, value)
	}
	req.Header.Set("Range", "bytes=0-511")
	resp, err := nativeSwitchHTTP.Do(req)
	if err != nil {
		return nativeAsset{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusPartialContent && resp.StatusCode != http.StatusOK {
		return nativeAsset{}, errors.New("playback: audio URL rejected")
	}
	prefix, err := io.ReadAll(io.LimitReader(resp.Body, 512))
	if err != nil || core.DetectAudioExtBySignature(prefix) == "" ||
		strings.HasPrefix(strings.ToLower(resp.Header.Get("Content-Type")), "text/html") {
		return nativeAsset{}, errors.New("playback: invalid audio response")
	}
	// AVFoundation still determines whether the actual stream plays.
	return asset, nil
}

// Search rows retain source identities in memory. Recheck identity and current
// entitlement before spending the wider fallback search budget.
func resolveSearchAlternatives(ctx context.Context, original model.Song, raw string) (nativeAsset, error) {
	return (&playbackPolicy{}).searchRows(ctx, original, raw)
}

func (p *playbackPolicy) searchRows(ctx context.Context, original model.Song, raw string) (nativeAsset, error) {
	var payload struct {
		Alternatives []json.RawMessage `json:"alternatives"`
	}
	if err := json.Unmarshal([]byte(raw), &payload); err != nil {
		return nativeAsset{}, err
	}
	identity := identifyRecording(original)
	seen := map[string]bool{}
	budget, cancel := context.WithTimeout(ctx, 4*time.Second)
	defer cancel()
	for _, row := range payload.Alternatives[:min(12, len(payload.Alternatives))] {
		song, err := decodeNativeSong(string(row))
		if err != nil || song.Source == original.Source || seen[song.Source+":"+song.ID] || !p.eligible(*song) || isLocalMusicSource(song.Source) || song.Source == "apple" || song.Source == "spotify" {
			continue
		}
		if !sameSearchRecording(identity, identifyRecording(*song)) {
			continue
		}
		seen[song.Source+":"+song.ID] = true
		attempt, stop := context.WithTimeout(budget, 2*time.Second)
		asset, err := resolveAndProbe(attempt, *song)
		stop()
		if err == nil && ctx.Err() == nil {
			return asset, nil
		}
		p.Failed = append(p.Failed, song.Source+":"+song.ID)
		if budget.Err() != nil {
			break
		}
	}
	return nativeAsset{}, errors.New("no playable search alternative")
}
