package web

import (
	"regexp"
	"strings"
	"unicode/utf8"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

var (
	isrcPattern        = regexp.MustCompile(`^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$`)
	recordingIDPattern = regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`)
)

type recordingIdentity struct {
	title, artist, album, version string
	isrc, mbid                    string
	duration                      int
}

func identifyRecording(song model.Song) recordingIdentity {
	key := recordingIdentity{
		title: core.SearchMatchText(song.Name), artist: core.SearchMatchText(song.Artist),
		album: core.SearchMatchText(singleSuffix.ReplaceAllString(song.Album, "")), version: nativeVersionSignature(&song),
		duration: song.Duration,
	}
	for name, value := range song.Extra {
		switch strings.ToLower(name) {
		case "isrc":
			code := strings.ReplaceAll(strings.ToUpper(strings.TrimSpace(value)), "-", "")
			if isrcPattern.MatchString(code) {
				key.isrc = code
			}
		case "mb_recording_id", "musicbrainz_recording_id":
			code := strings.ToLower(strings.TrimSpace(value))
			if recordingIDPattern.MatchString(code) {
				key.mbid = code
			}
		}
	}
	return key
}

// Only compares recording identity. Media availability is checked separately.
// A release ID or an artist ID is never a substitute for a recording ID.
func scoreRecording(left, right recordingIdentity) float64 {
	if left.version != right.version ||
		(left.title != "" && left.title == right.title && left.artist != "" && right.artist != "" && left.artist != right.artist) ||
		(left.version != "" && left.album != "" && right.album != "" && left.album != right.album && (left.isrc == "" || left.isrc != right.isrc) && (left.mbid == "" || left.mbid != right.mbid)) ||
		(left.isrc != "" && right.isrc != "" && left.isrc != right.isrc) ||
		(left.mbid != "" && right.mbid != "" && left.mbid != right.mbid) {
		return 0
	}
	knownDuration := left.duration > 0 && right.duration > 0
	difference := core.IntAbs(left.duration - right.duration)
	if knownDuration && difference > 5 {
		return 0
	}
	if left.isrc != "" && left.isrc == right.isrc {
		return 1.4
	}
	if left.mbid != "" && left.mbid == right.mbid {
		return 1.3
	}
	if !knownDuration || difference > 3 || left.title == "" || right.title == "" ||
		left.artist == "" || right.artist == "" || left.artist != right.artist {
		return 0
	}
	albumMatches := left.album != "" && left.album == right.album
	if left.title == right.title {
		if albumMatches {
			return 1.1
		}
		// Catalogs can use different release titles for the same single.
		// Keep this weaker match tied to near-identical length and artist.
		if difference <= 2 && (left.album == "" || right.album == "" || left.album == left.title || right.album == right.title) {
			return 1
		}
		return 0
	}
	if albumMatches && difference <= 1 && utf8.RuneCountInString(left.title) >= 8 &&
		utf8.RuneCountInString(right.title) >= 8 && core.SimilarityScore(left.title, right.title) >= .90 {
		return .95
	}
	return 0
}
