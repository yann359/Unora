package main

import (
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"testing"
)

func TestMain(m *testing.M) {
	root, err := os.MkdirTemp("", "unora-android-")
	if err != nil {
		panic(err)
	}
	cwd, _ := os.Getwd()
	if err := configure(root); err != nil {
		panic(err)
	}
	code := m.Run()
	os.Chdir(cwd)
	os.RemoveAll(root)
	os.Exit(code)
}
func TestGate(t *testing.T) {
	for _, s := range []string{`{"action":"downloads.enqueue"}`, `{"action":"cookies.get"}`, `{"action":"resolve","params":{"source":"local","id":"file:///secret"}}`, `{"action":"resolve","params":{"source":"qq","is_vip":true}}`, "bad"} {
		if !strings.Contains(dispatch(1, s), "error") {
			t.Error("unexpected permission")
		}
	}
	if !strings.Contains(dispatch(2, `{"action":"sources"}`), "netease") {
		t.Fatal("missing catalog")
	}
}
func TestMetadata(t *testing.T) {
	if os.Getenv("UNORA_METADATA") != "1" {
		t.Skip("opt-in network")
	}

	fmt.Println(dispatch(3, `{"action":"sources"}`))
	for i, req := range []string{`{"action":"search","params":{"q":"周杰伦","sources":["netease","kugou","kuwo","apple","migu","qq"]}}`, `{"action":"recommend","params":{"sources":["netease","kuwo"]}}`, `{"action":"toplists","params":{"sources":["netease","kuwo"]}}`} {
		var reply struct{ Data map[string]json.RawMessage }
		if json.Unmarshal([]byte(dispatch(int64(4+i), req)), &reply) != nil {
			t.Error("bad response")
			continue
		}
		if len(reply.Data[[]string{"songs", "playlists", "toplists"}[i]]) <= 2 {
			t.Error("no data")
		}
		for k, v := range reply.Data {
			var rows []json.RawMessage
			if json.Unmarshal(v, &rows) == nil {
				fmt.Println(k, len(rows))
			}
		}
	}
}
func TestNoDesktopSettingsFile(t *testing.T) {
	if os.Getenv("MUSIC_DL_CONFIG_DB") != ":memory:" {
		t.Fatal("desktop DB enabled")
	}
	if !strings.Contains(dispatch(20, `{"action":"sources"}`), "soda") {
		t.Fatal("missing sources")
	}
	if _, err := os.Stat("settings.db"); !os.IsNotExist(err) {
		t.Fatal("unexpected file database")
	}
}
