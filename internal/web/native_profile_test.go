package web

import (
	"encoding/json"
	"strings"
	"testing"
)

func TestPlatformProfileEvidence(t *testing.T) {
	for _, tc := range []struct{ source, input, id, plan string }{
		{"bilibili", `{"code":0,"data":{"isLogin":true,"mid":123,"uname":"风","face":"https://i0.hdslb.com/a.png","vipStatus":1,"vipType":2,"vipDueDate":1900000000000}}`, "123", "年度大会员"},
		{"bilibili", `{"code":0,"data":{"isLogin":false,"mid":123}}`, "", ""},
		{"bilibili", `{"data":{"isLogin":true,"mid":123}}`, "", ""},
		{"soda", `{"status_code":0,"my_info":{"id":"1234","nickname":"云"}}`, "1234", ""},
		{"netease", `{"code":200,"profile":{"userId":123,"nickname":"海","vipType":0,"avatarUrl":"https://example.com/?private=123"}}`, "123", ""},
		{"netease", `{"code":301,"profile":{"userId":123}}`, "", ""},
		{"qq", `{"code":200,"profile":{"userId":123}}`, "", ""},
	} {
		result := parseNativeProfile(tc.source, []byte(tc.input))
		if tc.id != result.ID || tc.plan != result.Plan || (tc.id != "") != (result.Status == "verified") {
			t.Fatalf("%s incorrect profile %+v", tc.source, result)
		}
		b, _ := json.Marshal(result)
		if strings.Contains(string(b), "private") {
			t.Fatal("sensitive URL leaked")
		}
	}
}
