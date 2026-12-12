package web

import (
	"errors"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/model"
)

// The native bridge must not use the web handler's auto-save side effect.
// Keep one current challenge per source. No provider messages or MFA payloads
// are passed to the UI. A late response cannot install a session.
var nativeChallenges = struct {
	sync.Mutex
	current map[string]*model.QRLoginSession
}{current: make(map[string]*model.QRLoginSession)}

var qrHosts = map[string]string{
	"netease": "music.163.com", "kugou": "h5.kugou.com",
	"soda": "bff-pc.qishui.com", "bilibili": "account.bilibili.com",
}

func validNativeQR(s *model.QRLoginSession, source string) bool {
	if s == nil || s.Source != source || s.Key == "" || strings.Contains(s.Key, "|") || s.ExpiresAt <= time.Now().Unix() {
		return false
	}
	u, err := url.Parse(s.URL)
	return err == nil && u.Scheme == "https" && u.User == nil && u.Host != "" && u.Host == qrHosts[source]
}

var nativeQRCheck = core.GetQRLoginCheckFunc

func nativeLoginQR(source, key string, create bool) (any, error) {
	failure := errors.New("暂时无法验证扫码请求，请稍后重试")
	if !nativeMembership(source, coreQRLoginSources()) {
		return nil, failure
	}
	nativeChallenges.Lock()
	active := nativeChallenges.current[source]
	if create {
		active = &model.QRLoginSession{}
		nativeChallenges.current[source] = active
	}
	nativeChallenges.Unlock()
	if create {
		fn := core.GetQRLoginCreateFunc(source)
		if fn == nil {
			return nil, failure
		}
		s, err := boundedSourceCall(source, "login-create", source, 12*time.Second, fn)
		if err != nil || !validNativeQR(s, source) {
			return nil, failure
		}
		clean := &model.QRLoginSession{Source: source, Key: s.Key, URL: s.URL, ExpiresAt: s.ExpiresAt}
		nativeChallenges.Lock()
		defer nativeChallenges.Unlock()
		if nativeChallenges.current[source] != active {
			return nil, failure
		}
		nativeChallenges.current[source] = clean
		return clean, nil
	}
	if active == nil || active.Key != key || !validNativeQR(active, source) {
		return nil, failure
	}
	fn := nativeQRCheck(source)
	if fn == nil {
		return nil, failure
	}
	r, err := boundedSourceCall(source, "login-check", key, 10*time.Second, func() (*model.QRLoginResult, error) { return fn(key) })
	if err != nil || r == nil || r.Source != source || r.Key != key {
		return nil, failure
	}
	nativeChallenges.Lock()
	defer nativeChallenges.Unlock()
	if nativeChallenges.current[source] != active || !validNativeQR(active, source) {
		return nil, failure
	}
	out := &model.QRLoginResult{Source: source, Key: key, Status: r.Status}
	switch r.Status {
	case model.QRLoginStatusWaiting, model.QRLoginStatusScanned:
		if r.Extra["rate_limited"] == "true" {
			out.Message = "平台繁忙，稍后自动检查"
		}
		if r.Extra["encrypt_uid"] != "" || r.Extra["verify_params"] != "" {
			out.Status = model.QRLoginStatusFailed
			out.Message = "需要额外验证，请在官方客户端处理后重新连接"
			delete(nativeChallenges.current, source)
		}
	case model.QRLoginStatusSuccess:
		delete(nativeChallenges.current, source)
		out.Cookie = qrLoginCookieString(r)
		if out.Cookie == "" {
			return nil, failure
		}
	default:
		delete(nativeChallenges.current, source)
	}
	return out, nil
}
