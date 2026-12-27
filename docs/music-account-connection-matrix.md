# 音乐账号连接矩阵

## 1.5.0 测试版 · Coda 增强模式

2026-12-27。按内置服务登记，切回经典模式后继续使用原有的音乐服务和账号界面。下表记录已实现的路径。登录、会员、资料库和单曲许可分别判断，任何一项都不能代替另一项。此次未使用私人账号。四个扫码入口仅在 Go 层实测创建，未确认或读取私人内容。

| 平台 | 登录和外部条件 | 资料 / 会员 | 个人歌单 | 音频 |
|---|---|---|---|---|
| 汽水音乐 | 扫码，风控验证须回官方客户端 | 查询本人资料，会员未知 | 读取、手动导入 | 逐曲验证 |
| 网易云音乐 | 扫码 | 查询本人昵称、ID 和头像，会员未知 | 读取、手动导入 | 逐曲验证 |
| Spotify | 自有应用、授权回调、获准用户，系统浏览器 PKCE | /me 资料及明确返回的 product，无字段显示未知 | 按授权读取、手动导入，另探测收藏读取权限 | 仅在有授权预览时试听，完整播放走官方客户端 |
| Bilibili | 扫码 | 登录标志与用户 ID 一起验证，大会员状态和到期日按响应显示 | 未接入 | 逐条验证 |
| QQ 音乐 | 未取得合作授权，不提供冒用登录。保留合法已有会话 | 未接入 | 已有权限可请求读取 | 逐曲验证 |
| YouTube Music | 无原生服务，未接入 Google 授权及对应的音乐服务 | 未接入 | 未接入 | 未接入 |
| Apple Music | 系统 MusicKit，实际签名应用需具备能力。网页路径另需自有 HTTPS 中转和回调 | 不返回 Apple ID 头像或昵称，目录播放资格另验 | 读取资料库，手动导入 | 预览或主动使用系统音乐，需订阅和曲目权限 |
| 酷狗音乐 | 扫码 | 单独身份与会员未核实，歌单响应不等于身份 | 读取、手动导入 | 逐曲验证 |
| 酷我音乐 | 未接入可验证的应用授权 | 未接入 | 未接入 | 逐曲验证 |
| 咪咕、5sing、Jamendo、JOOX、千千音乐 | 各保留原有服务，不新增官方登录 | 未接入 | 无独立的个人歌单读取接口 | 各自服务逐曲验证 |

本地收藏仍由原资料库管理，无第三方账号写入。歌单同步以重新读取和用户确认导入为准，无后台双向写回。账号副本在本机设备专属钥匙串，按来源与 UUID 分开。可在账号备份页逐个创建、恢复、删除。断开当前会话不会同步删除明确保留的副本。Apple 系统账号由系统设置管理。已过期的授权无法靠备份续期。

### 参考实现和安全边界

- 核对 [Coda v0.1.7](https://github.com/Wow-CaiCai/Coda/tree/1e8deb626ff2b2d270bd967a2a9e1c8f674b8c4c) 的 AGPL-3.0 和插件文档。既有清单和 ZIP 读取代码保留原署名。Coda 的 auth@1、library@1、playback.audio@1 是不同能力，部分登录依赖网页会话与插件自己的网络、存储等权限。Unora 内置平台从 GoBridge 注册，按实际能力进入系统或扫码流程。
- [社区仓库](https://github.com/GJY1026/coda-plugins) 未确认可统一移植全部插件的许可。只对 [索引](https://raw.githubusercontent.com/GJY1026/coda-plugins/main/index.json) 和包内静态声明进行比较。读取到 17 项，九个重点包通过索引哈希校验，无脚本执行或再分发。
- 对包的静态抽查显示，网易云、Bilibili、QQ 和酷我包含扫码和网页会话相关逻辑，汽水依赖扫码和网页环境，酷狗包含扫码流程，Apple Music 使用 MusicKit 和网页会话，Spotify、YouTube Music 包含网页及 OAuth 流程。声明和脚本标识不能证明平台已授予 Unora 相同资格。
- 仅在指定仓库 Raw 发生 5xx 或部分临时传输问题时，向同仓库 main 的 GitHub Contents 再请求一次。拒绝不安全重定向。索引限 1 MB，包和解包总量各限 512 KB。索引校验和只验证文件一致性，不认证作者。任意远程脚本、网络、宿主密钥和跨平台授权不开放。内置插件随应用升级或回到旧包。离线模板保留上一版，回退后默认停用。
- 参考 [MusicKit 授权](https://developer.apple.com/documentation/musickit/musicauthorization)、[Spotify 当前用户资料](https://developer.spotify.com/documentation/web-api/reference/get-current-users-profile) 和 [Google OAuth](https://developers.google.com/youtube/data/guides/authentication)。缺少服务授权时不使用别的客户端身份。

## 1.4.0 分支测试

Build 127 的模拟器已通过账号入口、官方授权入口和受控过期响应测试。包内 Spotify Client ID 为空。未使用真人账号验证网易云、酷狗、汽水或 B 站扫码。Apple Music 订阅、Spotify 授权与实际播放均待真机验证。QQ 音乐和酷我没有新增可验证的第三方登录。

下表 1.3.0 的授权路径和资格边界继续适用。本次未使用真人账号。增强模式的本机账号副本按平台和 UUID 存储在设备专属钥匙串。兼容会话切换后重新探测歌单接口，不能验证身份、收藏、会员与单曲权限时保持未验证。Spotify 使用同一开发者应用的 PKCE 会话，切换后重新查询资料、歌单、收藏与播放状态。刷新令牌失效需重新授权。Apple Music 由系统切换。QQ 音乐、酷我未新增官方一键授权。插件无法获取账号数据。断开当前会话和移除已保存副本为独立操作。

## 1.3.0 验证边界

|来源|接入与本轮证据|资料、歌单和收藏|实际播放|
|---|---|---|---|
|Apple Music|原生 MusicKit 优先，系统授权与浏览器会话分开。无真实授权|验证 storefront、个人歌单与资料库歌曲。Apple ID 身份和收藏不能由此推断|订阅 + 逐曲可用性检查，用户主动交给系统音乐。签名、订阅与真机音频待测|
|Spotify|PKCE 自动回调、Keychain 刷新。发行包缺少开发者应用标识|/me、/me/playlists、/me/tracks 分开验证，老授权可能需要重授权。仅受控响应测试|/me/player 只检查状态，整曲仍需官方客户端，实机未测|
|网易云|实测可创建登录码|扫码确认后检查个人歌单，身份和收藏未独立验证|待实测|
|酷狗|实测可创建登录码|同上|待实测|
|汽水|实测可创建登录码，遇二次验证返回官方渠道|个人歌单可发起验证，身份、收藏未验|待实测|
|QQ 音乐|无自有合作登录资格，不借用其他应用标识|已有合法授权可检查个人歌单，不宣称已验证身份或收藏|待实测|
|酷我|未确认受支持的第三方账号接入，未开放扫码|现有上游不支持个人歌单，身份与收藏不可验|待实测|
|B 站|实测可创建登录码|无独立个人歌单验证，不显示已连接|待实测|

所有扫码平台均未完成真人扫码、单设备唤起、回跳与授权账号验收。兼容凭证可在高级设置管理。音乐库、会员及实际曲目权限互相独立。平台不接管链接时，单台手机能否完成授权取决于官方网页和客户端能力。

## 历史基线（以下为旧版本记录）

2026-11-22。审计基线 dbf11ae / 已交付 Build 54，用户设备实际安装版本未知。下列“验证”列指实现采用的证据，本轮没有真实账号授权记录。

| 平台 | 授权与资格 | 账号验证与资料 | 个人歌单及收藏 | 完整播放 | 真机 / 真实授权 |
|---|---|---|---|---|---|
| Apple Music | 首选系统 MusicAuthorization；签名 App ID 启用 MusicKit。可选已部署的 MusicKit JS 网站 | MusicDataRequest 请求用户服务；Apple 不提供 Apple ID 昵称或头像 | /me/library/playlists 与 songs，分页；已有导入器。资料库歌曲与收藏是不同集合 | 本播放器未接入 DRM 完整播放 | 未测试 |
| Spotify | 自有应用公开 Client ID、PKCE、ASWebAuthenticationSession、Keychain。开发模式所有者 Premium，通常最多五名获准用户 | /v1/me 返回 ID、昵称，可用时有头像 | /me/playlists，受 scope 和平台模式限制；本轮不请求收藏歌曲权限 | 授权不提供整曲音频 | 未测试 |
| QQ 音乐 | 原依赖的 QQ、微信扫码内置第三方标识，原生桥接停止发起这两种流程；保留本人合法凭证。腾讯特定合作产品有音乐服务，未证实本 App 获开放 OAuth 资格 | 适配器只能探测歌单读取；没有独立身份接口 | Go 适配器，收藏列表依响应；不承诺收藏曲目 | 依原适配器与权利 | 未测试 |
| 网易云 | 既有兼容扫码及凭证，未证实第三方开放授权资格 | 兼容歌单接口，不能据此确认昵称或身份 | Go 用户歌单适配器；未验证收藏歌曲权限 | 依原适配器与权利 | 未测试 |
| 汽水 | 保留合法凭证输入；没有已验证可供本 App 使用的官方 OAuth | 兼容接口受平台限制 | 有 Go 歌单适配器，外部可用性未确认 | 依原适配器与权利 | 未测试 |
| 酷我 | 保留合法凭证配置；无已确认可用的官方个人授权 | 当前适配器没有身份验证接口 | 无用户歌单适配器；不展示虚构歌单 | 依原适配器与权利 | 未测试 |

## 开发者配置

1. Apple 原生：在 Certificates, Identifiers & Profiles 找到实际签名使用的显式 App ID，启用 MusicKit App Service，更新签名配置，再安装并允许媒体访问。MusicKit 自动管理开发者与用户令牌。单独写 entitlement 或用 SideStore 重签不能赋予账号服务资格。[Apple 服务设置](https://developer.apple.com/help/account/services/musickit/) · [自动生成令牌](https://developer.apple.com/documentation/musickit/using-automatic-token-generation-for-apple-music-api)
2. Apple 浏览器：MusicKit on the Web 面向网站；本项目可选中转需要自有 HTTPS 服务、Media ID、来源域和服务器密钥；原生路径独立运行。自定义 Scheme 负责返回，不是通用网页 Apple ID 登录。Universal Links 还需真实域名、AASA 和匹配签名。[用户令牌说明](https://developer.apple.com/documentation/applemusicapi/user-authentication-for-musickit)
3. Spotify：在 Dashboard 注册自己的应用，登记页面中完整的回调地址，并将测试用户加入允许名单。将公开 Client ID 填入开发者配置，打开官方授权。禁止在 App 填入 Secret。自定义 Scheme 需由该应用后台接受。[官方回调说明](https://developer.spotify.com/blog/2025-02-12-increasing-the-security-requirements-for-integrating-with-spotify) · [2026 配额](https://developer.spotify.com/documentation/web-api/tutorials/february-2026-migration-guide)
4. QQ 音乐：[腾讯物联网音乐服务](https://main.qcloudimg.com/raw/document/product/pdf/1081_67436_cn.pdf)有特定产品和接入范围。项目没有合作应用 ID 或授权合同的可验证证据。上线正式 QQ 音乐身份或收藏接口前需由平台确认本 App 接入资格、接口及 scope。其他兼容来源同样保留能力边界。

汽水与抖音可使用关联账号，但已核对的抖音登录和端内音乐收藏 scope 没有表明本 App 获得汽水个人资料库读取资格。[抖音能力概览](https://developer.open-douyin.com/docs/resource/zh-CN/dop/ability/common-solution)
