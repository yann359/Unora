// Unora Android, AGPL-3.0. No server or caller-defined routes.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"sync"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/go-music-dl/internal/spotify"
	"github.com/guohuiyuan/go-music-dl/internal/web"
)

func main() {}

var active sync.Map

func configure(dir string) error {
	if !filepath.IsAbs(dir) {
		return errors.New("storage")
	}
	if err := os.Chdir(dir); err != nil {
		return err
	}
	// Android persists preferences in DataStore. The desktop SQLite VFS
	// uses Linux-only filesystem calls (notably lstat on amd64) that
	// Android disallows. Only keep the connector defaults in memory.
	if err := os.Setenv("MUSIC_DL_CONFIG_DB", ":memory:"); err != nil {
		return err
	}
	for key, name := range map[string]string{"MUSIC_DL_COOKIE_FILE": "cookies.json", "TMPDIR": "."} {
		if err := os.Setenv(key, filepath.Join(dir, name)); err != nil {
			return err
		}
	}
	core.EnableNativeAppleAuthorization()
	spotify.EnableNativeAuthorization()
	return nil
}

func dispatch(id int64, raw string) (out string) {
	const fail = `{"error":"请求失败，请检查网络或更换音源"}`
	defer func() {
		if recover() != nil {
			out = fail
		}
	}()
	var r struct {
		Action string
		Params json.RawMessage
	}
	if len(raw) > 8<<20 || json.Unmarshal([]byte(raw), &r) != nil {
		return fail
	}
	ctx, cancel := context.WithTimeout(context.Background(), 22*time.Second)
	active.Store(id, cancel)
	defer active.Delete(id)
	defer cancel()
	var err error
	switch r.Action {
	case "init":
		var dir string
		if json.Unmarshal(r.Params, &dir) != nil || configure(dir) != nil {
			return fail
		}
		return `{"data":{}}`
	case "resolve":
		var s struct {
			Source string
			IsVIP  bool `json:"is_vip"`
		}
		if json.Unmarshal(r.Params, &s) != nil || !core.IsMusicPlatform(s.Source) || (s.IsVIP && core.CM.Get(s.Source) == "" && s.Source != "apple" && s.Source != "spotify") {
			return `{"error":"需登录或此曲目不可用"}`
		}
		out, err = web.NativePlaybackAssetContext(ctx, string(r.Params), false)
		if err != nil {
			return `{"error":"未取得播放权限或音源暂不可用"}`
		}
	case "sources", "search", "recommend", "toplists", "detail", "lyric", "qr.create", "qr.check", "accounts.profile", "user_playlists", "cookies.save":
		out, err = web.NativeClientRequestContext(ctx, raw)
	default:
		return fail
	}
	if err != nil || len(out) > 24<<20 {
		return fail
	}
	return out
}
