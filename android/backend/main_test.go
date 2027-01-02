package main

import (
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"testing"
)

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
	t.Chdir(t.TempDir())
	if err := configure(mustDir()); err != nil {
		t.Fatal(err)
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
func mustDir() string { d, _ := os.Getwd(); return d }
