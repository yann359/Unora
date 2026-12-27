package web

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"

	"github.com/guohuiyuan/go-music-dl/core"
	"github.com/guohuiyuan/music-lib/netease"
)

// The bridge accepts a platform ID only. Neither the endpoint nor the
// credential can be supplied by a downloaded manifest.
type nativeProfile struct {
	Status  string `json:"status"`
	ID      string `json:"id,omitempty"`
	Name    string `json:"name,omitempty"`
	Avatar  string `json:"avatar,omitempty"`
	Plan    string `json:"plan,omitempty"`
	Expires int64  `json:"expires,omitempty"`
}

func profileAvatar(raw string, suffixes ...string) string {
	u, err := url.Parse(raw)
	if err != nil || u.User != nil || u.Port() != "" || u.RawQuery != "" || u.Fragment != "" || (u.Scheme != "https" && u.Scheme != "http") {
		return ""
	}
	for _, suffix := range suffixes {
		if strings.HasSuffix(strings.ToLower(u.Hostname()), "."+suffix) {
			u.Scheme = "https"
			return u.String()
		}
	}
	return ""
}

func parseNativeProfile(source string, data []byte) nativeProfile {
	var reply struct {
		Code       *int
		StatusCode *int `json:"status_code"`
		Profile    struct {
			UserID              int64
			Nickname, AvatarURL string
		}
		Data struct {
			IsLogin     bool
			Mid         int64
			Uname, Face string
			VipStatus   *int
			VipType     int
			VipDueDate  int64
		}
		Me struct {
			ID, Nickname string
			Avatar       struct{ Urls []string } `json:"larger_avatar_url"`
		} `json:"my_info"`
	}
	unknown := nativeProfile{Status: "unverified"}
	if json.Unmarshal(data, &reply) != nil {
		return unknown
	}
	p := nativeProfile{Status: "verified"}
	switch source {
	case "netease":
		if reply.Code != nil && *reply.Code == 301 {
			return nativeProfile{Status: "expired"}
		}
		v := reply.Profile
		if reply.Code == nil || *reply.Code != 200 || v.UserID <= 0 {
			return unknown
		}
		p.ID = strconv.FormatInt(v.UserID, 10)
		p.Name = v.Nickname
		p.Avatar = profileAvatar(v.AvatarURL, "music.126.net", "music.163.com")
	case "bilibili":
		v := reply.Data
		if reply.Code != nil && *reply.Code == -101 {
			return nativeProfile{Status: "expired"}
		}
		if reply.Code == nil || *reply.Code != 0 || !v.IsLogin || v.Mid <= 0 {
			return unknown
		}
		p.ID = strconv.FormatInt(v.Mid, 10)
		p.Name = v.Uname
		p.Avatar = profileAvatar(v.Face, "hdslb.com", "biliimg.com")
		if v.VipStatus != nil && *v.VipStatus == 1 {
			p.Plan = "大会员"
			if v.VipType == 2 {
				p.Plan = "年度大会员"
			}
			if v.VipDueDate > 0 {
				p.Expires = v.VipDueDate
			}
		} else if v.VipStatus != nil && *v.VipStatus == 0 {
			p.Plan = "非大会员"
		}
	case "soda":
		v := reply.Me
		if reply.StatusCode == nil || *reply.StatusCode != 0 || v.ID == "" || v.ID == "0" {
			return unknown
		}
		p.ID = v.ID
		p.Name = v.Nickname
		if len(v.Avatar.Urls) > 0 {
			p.Avatar = profileAvatar(v.Avatar.Urls[0], "byteimg.com", "douyinpic.com", "qishui.com")
		}
	default:
		return unknown
	}
	if len(p.Name) > 512 || len(p.ID) > 128 {
		return unknown
	}
	return p
}

func nativeAccountProfile(source string) nativeProfile {
	unavailable := nativeProfile{Status: "unavailable"}
	ctx, cancel := context.WithTimeout(context.Background(), 6*time.Second)
	defer cancel()
	var req *http.Request
	var err error
	switch source {
	case "netease":
		params, key := netease.EncryptWeApi(`{"csrf_token":""}`)
		form := url.Values{"params": {params}, "encSecKey": {key}}
		req, err = http.NewRequestWithContext(ctx, http.MethodPost, netease.UserAccountAPI, strings.NewReader(form.Encode()))
		if err == nil {
			req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
			req.Header.Set("Referer", netease.Referer)
		}
	case "bilibili":
		req, err = http.NewRequestWithContext(ctx, http.MethodGet, "https://api.bilibili.com/x/web-interface/nav", nil)
	case "soda":
		req, err = http.NewRequestWithContext(ctx, http.MethodGet, "https://api.qishui.com/luna/pc/me", nil)
	default:
		return nativeProfile{Status: "unsupported"}
	}
	if err != nil {
		return unavailable
	}
	credential := core.CM.Get(source)
	if credential == "" {
		return nativeProfile{Status: "disconnected"}
	}
	req.Header.Set("Cookie", credential)
	client := http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	resp, err := client.Do(req)
	if err != nil {
		return unavailable
	}
	defer resp.Body.Close()
	if resp.StatusCode == 401 {
		return nativeProfile{Status: "expired"}
	}
	if resp.StatusCode != 200 {
		return unavailable
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, 256*1024+1))
	if err != nil || len(body) > 256*1024 || core.CM.Get(source) != credential {
		return unavailable
	}
	return parseNativeProfile(source, body)
}
