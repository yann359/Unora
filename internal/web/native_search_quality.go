package web

import (
	"encoding/json"
	"errors"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
	"github.com/mozillazg/go-pinyin"
)

var (
	versionSuffix    = regexp.MustCompile(`(?i)\s*(?:[\(\[【].*?[\)\]】]|[-–—]\s*(?:live|remix|cover|demo|instrumental|remaster.*))\s*$`)
	singleSuffix     = regexp.MustCompile(`(?i)\s*[-–—]\s*(?:single|ep)$`)
	yearInAlbum      = regexp.MustCompile(`(?:^|\D)(?:19|20)\d{2}(?:\D|$)`)
	secondaryRelease = regexp.MustCompile(`(?i)精选|合辑|致敬|翻唱|串烧|铃声|片段|短视频|抖音|伴奏|合集|greatest hits|tribute|karaoke|covers?\b|medley|best of`)
)

type searchTerm struct {
	text, base, version, phonetic string
}

func newSearchTerm(raw string) searchTerm {
	clean := core.NormalizeSearchQuery(raw)
	q := searchTerm{text: recordingText(clean), version: nativeVersionSignature(&model.Song{Name: clean})}
	q.base = q.text
	if q.version != "" {
		q.base = recordingText(switchVersionEnglish.ReplaceAllString(clean, ""))
		for _, token := range []string{"现场版", "翻唱版"} {
			q.base = strings.ReplaceAll(q.base, token, "")
		}
		for token := range versionTerms {
			q.base = strings.ReplaceAll(q.base, token, "")
		}
	}
	if strings.ContainsFunc(q.base, func(r rune) bool { return unicode.Is(unicode.Han, r) }) {
		q.phonetic, _ = romanize(q.base)
	}
	return q
}

// Keep Latin words and digits in mixed-language titles.
func romanize(text string) (string, string) {
	var full, initials strings.Builder
	args := pinyin.NewArgs()
	for _, r := range text {
		if unicode.Is(unicode.Han, r) {
			if syllables := pinyin.SinglePinyin(r, args); len(syllables) > 0 && len(syllables[0]) > 0 {
				full.WriteString(syllables[0])
				initials.WriteByte(syllables[0][0])
				continue
			}
		}
		full.WriteRune(r)
		initials.WriteRune(r)
	}
	return full.String(), initials.String()
}

func (q searchTerm) phoneticMatch(title, artist string) int {
	if len(q.base) < 2 || (q.phonetic == "" && !strings.ContainsFunc(title+artist, func(r rune) bool { return unicode.Is(unicode.Han, r) })) {
		return 0
	}
	name, short := romanize(title)
	if q.phonetic != "" {
		if q.phonetic == title && utf8.RuneCountInString(title) >= 4 {
			return 138
		}
		if q.phonetic == name && utf8.RuneCountInString(title) >= 2 {
			return 119
		}
		return 0
	}
	singer, initials := romanize(artist)
	switch q.base {
	case name + singer, singer + name, short + initials, initials + short:
		return 153
	case name:
		return 148
	case short:
		return 137
	case singer, initials:
		return 86
	}
	return 0
}

func (q searchTerm) relevance(id recordingIdentity, base string, extra map[string]string) int {
	needle := q.base
	score := 0
	switch {
	case needle == "":
		break
	case id.artist != "" && (needle == base+id.artist || needle == id.artist+base):
		score = 228
	case q.text == id.title || needle == base:
		score = 145
	case needle == id.artist:
		score = 105
	case needle == id.album:
		score = 88
	case strings.Contains(base, needle):
		score = 69
	case strings.Contains(id.artist, needle):
		score = 45
	case strings.Contains(id.album, needle):
		score = 32
	default:
		score = q.phoneticMatch(base, id.artist)
		if score == 0 && len(base) <= 192 && len(needle) <= 192 && utf8.RuneCountInString(needle) >= 4 &&
			core.SimilarityScore(needle, base) >= .75 {
			score = 60
		}
	}
	for _, field := range []string{"alias", "translated_name", "original_title"} {
		if extra[field] != "" && recordingText(extra[field]) == needle {
			score = max(score, 140)
		}
	}
	if q.version != "" {
		if score == 0 && needle != "" {
			return -60
		}
		if id.version == q.version {
			score += 90
		} else if strings.Contains(","+id.version+",", ","+q.version+",") {
			score += 50
		} else {
			score -= 55
		}
	} else if id.version != "" {
		score -= 64
	}
	return score
}

type rankedSong struct {
	index, score, play      int
	id                      recordingIdentity
	source, key, base, work string
	year                    int
}

func catalogEvidence(s nativeClientSong, id recordingIdentity, extra map[string]string) int {
	score := 0
	if id.isrc != "" || id.mbid != "" {
		score += 7
	}
	if s.Album != "" {
		score += 4
	}
	if s.AlbumID != "" {
		score += 3
	}
	if s.Duration >= 90 && s.Duration <= 720 {
		score += 4
	} else if s.Duration > 0 && s.Duration < 60 {
		score -= 14
	}
	if secondaryRelease.MatchString(s.Album) {
		score -= 12
	}
	if yearInAlbum.MatchString(s.Album) && extra["release_date"] == "" {
		score -= 11
	}
	if singleSuffix.MatchString(s.Album) {
		score -= 3
	}
	if id.album != "" && id.album != id.title && !secondaryRelease.MatchString(s.Album) {
		score += 4
	}
	if extra["copyright"] != "" || extra["label"] != "" {
		score += 3
	}
	if id.artist != "" && recordingText(extra["composer"]) == id.artist {
		score += 5
	}
	if credit := id.original; credit != "" && id.artist != "" {
		if credit == id.artist {
			score += 40
		} else {
			score -= 42
		}
	}
	if id.isrc != "" && strings.EqualFold(strings.ReplaceAll(extra["original_isrc"], "-", ""), id.isrc) {
		score += 32
	}
	if popularity, err := strconv.Atoi(extra["popularity"]); err == nil {
		score += max(0, min(5, popularity/20))
	}
	if year := releaseYear(extra); year > 0 {
		score += min(5, max(0, (time.Now().Year()-year)/5))
	}
	return score
}

// Only compare first release dates within an identified musical work.
// A title alone cannot connect different compositions.
func releaseYear(extra map[string]string) int {
	for _, field := range []string{"original_release_date", "first_release_date", "release_date"} {
		raw := strings.TrimSpace(extra[field])
		if len(raw) < 4 {
			continue
		}
		if len(raw) == 10 || len(raw) == 13 {
			if epoch, err := strconv.ParseInt(raw[:10], 10, 64); err == nil {
				raw = strconv.Itoa(time.Unix(epoch, 0).UTC().Year())
			}
		}
		if year, err := strconv.Atoi(raw[:4]); err == nil && year >= 1877 && year <= time.Now().Year() {
			return year
		}
	}
	return 0
}

func workKey(extra map[string]string) string {
	if w := strings.ToLower(extra["musicbrainz_work_id"]); recordingIDPattern.MatchString(w) {
		return w
	}
	if w := core.NormalizeText(extra["iswc"]); len(w) == 11 && w[0] == 't' {
		if _, err := strconv.ParseUint(w[1:], 10, 64); err == nil {
			return w
		}
	}
	return ""
}

func playPreference(s nativeClientSong, extra map[string]string, latency int) int {
	if isLocalMusicSource(s.Source) {
		return 120
	}
	if extra["is_playable"] == "false" {
		return -2
	}
	if s.Source == "apple" || s.Source == "spotify" {
		return 5
	}
	connected := core.CM.Get(s.Source) != ""
	if s.IsVIP && !connected {
		return -1
	}
	score := 55
	if connected {
		score += 12
	}
	if s.IsVIP {
		score -= 8
	}
	if s.Bitrate > 0 {
		score += min(s.Bitrate/64, 8)
	}
	if extra["quality"] == "lossless" || extra["sq_hash"] != "" {
		score += 6
	}
	if latency > 0 {
		score -= min(10, latency/400)
	}
	return score
}

// A weak metadata-only row cannot bridge two incompatible standard IDs.
// Compare every member, including the first and last duration in the group.
func sameSearchRecording(a, b recordingIdentity) bool {
	if a.artist == "" || b.artist == "" || a.title == "" || b.title == "" || a.artist != b.artist || a.title != b.title {
		return false
	}
	strength := scoreRecording(a, b)
	if strength >= 1.3 {
		return true
	}
	if a.version != "" && a.album != b.album {
		return false
	}
	return strength >= 1
}

// Results contain indices into the original list. No playback URL, signed
// metadata or user library row is rewritten by the ranker.
func rankSearch(query string, rows []nativeClientSong, latencies map[string]int) [][]int {
	q := newSearchTerm(query)
	ranks := make([]rankedSong, 0, len(rows))
	earliest := map[string]int{}
	albumTracks := map[string]string{}
	performances := map[string]bool{}
	artistNames := map[string]map[string]bool{}
	for index, s := range rows {
		extra := parseSongExtraQuery(s.Extra)
		id := identifyRecording(model.Song{Source: s.Source, Name: s.Name, Artist: s.Artist, Album: s.Album, Duration: s.Duration, Extra: extra})
		base := id.title
		if id.version != "" {
			base = recordingText(versionSuffix.ReplaceAllString(core.NormalizeSearchQuery(s.Name), ""))
		}
		score := q.relevance(id, base, extra) + catalogEvidence(s, id, extra)
		work, year := id.work, releaseYear(extra)
		if work != "" && year > 0 && id.version == "" && (earliest[work] == 0 || year < earliest[work]) {
			earliest[work] = year
		}
		key := strings.Join([]string{id.artist, id.title, id.album, id.isrc, id.mbid, strconv.Itoa(s.Duration), s.Source, s.ID, s.Extra}, "\x00")
		ranks = append(ranks, rankedSong{index: index, score: score, play: playPreference(s, extra, latencies[s.Source]), id: id, source: s.Source, key: key, base: base, work: work, year: year})
		if base != "" && id.artist != "" {
			pair := base + "\x00" + id.artist
			if id.album != "" && id.version == "" {
				k := id.artist + "\x00" + id.album
				if prior, ok := albumTracks[k]; !ok {
					albumTracks[k] = base
				} else if prior != base {
					albumTracks[k] = ""
				}
			}
			if id.version == "live" {
				performances[pair] = true
			}
			if artistNames[base] == nil {
				artistNames[base] = map[string]bool{}
			}
			if utf8.RuneCountInString(id.artist) >= 3 {
				artistNames[base][id.artist] = true
			}
		}
	}
	sort.SliceStable(ranks, func(i, j int) bool {

		if ranks[i].score != ranks[j].score {
			return ranks[i].score > ranks[j].score
		}
		return ranks[i].key < ranks[j].key
	})
	type group struct {
		members []rankedSong
		score   int
		key     string
	}
	var groups []group
	buckets := map[string][]int{}
	for _, r := range ranks {
		pair := r.base + "\x00" + r.id.artist
		bucket := r.id.title + "\x00" + r.id.artist
		choice := -1
		eligible := !isLocalMusicSource(r.source) && r.id.artist != "未知歌手" && r.id.artist != "unknownartist" && rows[r.index].ID != ""
		if eligible {
			for _, g := range buckets[bucket] {
				compatible := true
				for _, member := range groups[g].members {
					if (member.source == r.source && (r.id.isrc == "" || r.id.isrc != member.id.isrc)) || !sameSearchRecording(r.id, member.id) {
						compatible = false
						break
					}
				}
				if compatible {
					choice = g
					break
				}
			}
		}
		score := r.score
		if r.work != "" && r.year > 0 && earliest[r.work] > 0 && r.year > earliest[r.work] {
			score -= 10
		}
		if track, ok := albumTracks[r.id.artist+"\x00"+r.id.album]; ok && track == "" && !secondaryRelease.MatchString(rows[r.index].Album) {
			score += 6
		}
		// A studio release accompanied by independently listed concert performances
		// is stronger evidence than a repost count. A tribute album can name a
		// competing artist without crediting them as the performer.
		if r.id.version == "" && performances[pair] && (r.work == "" || earliest[r.work] == 0) {
			score += 15
		}
		for artist := range artistNames[r.base] {
			if artist != r.id.artist && !strings.Contains(r.id.artist, artist) && strings.Contains(r.id.album, artist) && !strings.Contains(r.base, artist) {
				score -= 20
				break
			}
		}
		if choice < 0 {
			choice = len(groups)
			groups = append(groups, group{score: score, key: r.key})
			if eligible {
				buckets[bucket] = append(buckets[bucket], choice)
			}
		}
		g := &groups[choice]
		g.members = append(g.members, r)

		g.score = max(g.score, score)
	}
	// A duplicate source is not a vote. Only select the transport after
	// recording identity, group relevance and their tie breakers are fixed.
	for i := range groups {
		m := groups[i].members
		sort.SliceStable(m, func(i, j int) bool { return m[i].play > m[j].play })
	}
	sort.SliceStable(groups, func(i, j int) bool {
		if groups[i].score != groups[j].score {
			return groups[i].score > groups[j].score
		}
		return groups[i].key < groups[j].key
	})
	result := make([][]int, len(groups))
	for i, g := range groups {
		for _, m := range g.members {
			result[i] = append(result[i], m.index)
		}
	}
	return result
}

func rankSearchRequest(params map[string]json.RawMessage) ([][]int, error) {
	var rows []nativeClientSong
	var latency map[string]int
	if json.Unmarshal(params["songs"], &rows) != nil || len(rows) > 4096 {
		return nil, errors.New("invalid search candidates")
	}
	_ = json.Unmarshal(params["latency"], &latency)
	return rankSearch(nativeString(params, "q"), rows, latency), nil
}
