package web

// The iOS host calls these functions in-process. Audio never passes through
// the loopback HTTP server or the WebView.
import (
	"context"
	"encoding/json"
	"errors"
	"net/url"
	"strings"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

type nativeSong struct {
	ID       string          `json:"id"`
	Source   string          `json:"source"`
	Name     string          `json:"name"`
	Artist   string          `json:"artist"`
	Album    string          `json:"album"`
	AlbumID  string          `json:"album_id"`
	Link     string          `json:"link"`
	IsVIP    bool            `json:"is_vip"`
	Cover    string          `json:"cover"`
	Duration int             `json:"duration"`
	Extra    json.RawMessage `json:"extra"`
}

func decodeNativeSong(raw string) (*model.Song, error) {
	var input nativeSong
	if err := json.Unmarshal([]byte(raw), &input); err != nil {
		return nil, err
	}
	if strings.TrimSpace(input.ID) == "" || strings.TrimSpace(input.Source) == "" {
		return nil, errors.New("missing song id or source")
	}
	var extra map[string]string
	if len(input.Extra) > 0 && string(input.Extra) != "null" {
		var encoded string
		if json.Unmarshal(input.Extra, &encoded) == nil {
			extra = parseSongExtraQuery(encoded)
		} else if err := json.Unmarshal(input.Extra, &extra); err != nil {
			return nil, err
		}
	}
	return &model.Song{ID: input.ID, Source: input.Source, Name: input.Name,
		Artist: input.Artist, Album: input.Album, Cover: input.Cover,
		Duration: input.Duration, Extra: extra, AlbumID: input.AlbumID, Link: input.Link, IsVIP: input.IsVIP}, nil
}

func NativePlaybackAsset(raw string, fallback bool) (string, error) {
	return NativePlaybackAssetContext(context.Background(), raw, fallback)
}

type nativeAsset struct {
	URL       string            `json:"url"`
	Headers   map[string]string `json:"headers"`
	Temporary string            `json:"temporary"`
	Source    string            `json:"source"`
	ID        string            `json:"id"`
	Song      nativeClientSong  `json:"song"`
}

// NativePlaybackAssetContext resolves permitted playback media. Legacy I/O
// may outlive cancellation but remains inside its provider's call pool.
func NativePlaybackAssetContext(ctx context.Context, raw string, fallback bool) (output string, err error) {
	defer func() {
		if recover() != nil {
			output = ""
			err = nativePanicError("playback", "resolve")
		}
	}()
	song, err := decodeNativeSong(raw)
	if err != nil {
		return "", err
	}
	if !core.IsMusicPlatform(song.Source) && !isLocalMusicSource(song.Source) {
		return "", errors.New("此来源已移除，歌曲记录仍保留；可在现有来源中重新搜索或播放本地文件")
	}
	var asset nativeAsset
	if fallback && !isLocalMusicSource(song.Source) {
		ctx, cancel := context.WithTimeout(ctx, 15*time.Second)
		defer cancel()
		asset, err = resolveSearchAlternatives(ctx, *song, raw)
		if err != nil && ctx.Err() == nil {
			asset, err = resolveNativeFallback(ctx, *song)
		}
	} else {
		ctx, cancel := context.WithTimeout(ctx, 7*time.Second)
		defer cancel()
		asset, err = resolveNativeAsset(ctx, *song)
	}
	if err != nil {
		return "", err
	}
	result, err := json.Marshal(asset)
	return string(result), err
}

func resolveNativeAsset(ctx context.Context, song model.Song) (nativeAsset, error) {
	if song.Extra["is_playable"] == "false" {
		return nativeAsset{}, errors.New("playback: unavailable in this catalog")
	}
	var assetURL, temporary string
	headers := map[string]string{}
	if isLocalMusicSource(song.Source) {
		track, err := localMusicTrackByID(song.ID)
		if err != nil {
			return nativeAsset{}, err
		}
		assetURL = (&url.URL{Scheme: "file", Path: track.absPath}).String()
	} else {
		type unresolved struct{ url, temp string }
		identity, _ := json.Marshal(song)
		value, err := boundedSourceCallContext(ctx, song.Source, "playback-resolve", string(identity), func() (unresolved, error) {
			url, temp, err := nativePreparePlaybackSource(&song)
			return unresolved{url, temp}, err
		})
		if err != nil {
			return nativeAsset{}, err
		}
		temporary = value.temp
		if temporary != "" {
			assetURL = (&url.URL{Scheme: "file", Path: value.url}).String()
		} else {
			u, err := url.Parse(value.url)
			if err != nil || u.Hostname() == "" || (u.Scheme != "https" && u.Scheme != "http") {
				return nativeAsset{}, errors.New("source did not return an HTTP audio URL")
			}
			if u.Hostname() == "localhost" || u.Hostname() == "127.0.0.1" || u.Hostname() == "::1" || u.User != nil {
				return nativeAsset{}, errors.New("unsupported audio origin")
			}
			req, err := core.BuildSourceRequest("GET", value.url, song.Source, "")
			if err != nil {
				return nativeAsset{}, err
			}
			// Provider authorization belongs to stream resolution. Do not forward
			// account cookies or bearer tokens to CDN URLs and their redirects.
			for _, name := range []string{"User-Agent", "Referer"} {
				if value := req.Header.Get(name); value != "" {
					headers[name] = value
				}
			}
			assetURL = value.url
		}
	}
	return nativeAsset{URL: assetURL, Headers: headers, Temporary: temporary, Source: song.Source,
		ID: song.ID, Song: nativeSongs([]model.Song{song})[0]}, nil
}

// The iOS cache accepts direct, clear audio only. Protected formats remain in
// their official player. Resolving a source never allocates an entire track in Go.
var nativePreparePlaybackSource = func(song *model.Song) (string, string, error) {
	link, err := core.NativeStreamURL(song)
	return link, "", err
}
