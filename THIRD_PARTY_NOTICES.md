# 开源署名与资源使用

Unora 由 yann359 独立维护，原生客户端源自 [guohuiyuan/go-music-dl](https://github.com/guohuiyuan/go-music-dl) 及其贡献者。迁移基线为 [yann359/go-music-dl 的 9a71486](https://github.com/yann359/go-music-dl/tree/9a714866b9f44a83029332add6536964d36dca49)。两代仓库中的历史贡献均属于原作者。项目遵循 [GNU AGPL v3](LICENSE)。

| 随附组件 | 声明位置 |
| --- | --- |
| Go 运行时、音乐适配库 music-lib 和实际链接到 iOS 的 Go 模块 | 构建时按所用依赖读取 LICENSE、COPYING、NOTICE、COPYRIGHT。完整文本随 IPA 的 ThirdPartyNotices.txt 和对应 Release 提供。见 [采集脚本](ios/scripts/notices.py) 与 [依赖版本](go.mod)。 |
| APlayer 1.10.1、Sakana Widget 2.7.1 | MIT，原版权和完整文本见 [Web 资源许可](internal/web/templates/static/vendor/licenses)。 |
| Font Awesome Free 6.7.2 | 图标 CC BY 4.0、字体 SIL OFL 1.1、代码 MIT，见 [随附许可](internal/web/templates/static/vendor/licenses/FontAwesome-LICENSE.txt)。 |
| Gio 构建工具 | [随附许可](tools/gio-cmd/LICENSE)。 |

历史项目鸣谢 0xHJK/music-dl、CharlesPikachu/musicdl、metowolf/Meting、Suxiaoqinx/Netease_url、Suxiaoqinx/qqmusic_flac、chenmozhijin/LDDC、Zencok/baka-plugins 和 sodahub-org/sodam。原始说明见[迁移前的 README](https://github.com/yann359/go-music-dl/blob/9a714866b9f44a83029332add6536964d36dca49/README.md)。

**音乐和账号权限**。推荐、封面、搜索结果和歌词由各来源按请求提供，权利归相应权利人。仓库的软件许可证仅适用于其覆盖的代码。自行确认每首作品的聆听、导入、下载、同步或再分发权限。Jamendo 曲目的使用范围取决于各曲目标注的许可。UI 回归用的测试元数据和静音文件在隔离测试模式使用。

Apple Music 原生授权取决于 MusicKit 资格、用户许可及签名。Spotify 使用 PKCE 和开发者登记的应用。兼容适配器的存在无法证明平台批准了本项目，也无法保证每个地区或账号都能访问。个人侧载验收只应使用自有账号及获准的内容。参见[账号与平台矩阵](docs/music-account-connection-matrix.md)、[MusicKit](https://developer.apple.com/musickit/) 和 [Spotify 开发者政策](https://developer.spotify.com/policy)。

### Coda 插件包兼容

Copyright © Wow-CaiCai and Coda contributors. [Coda v0.1.7](https://github.com/Wow-CaiCai/Coda/tree/1e8deb626ff2b2d270bd967a2a9e1c8f674b8c4c) · GNU AGPL v3（全文见 LICENSE）。ios/MusicDL/PluginArchive.swift 和 PluginManifest.swift 改编自 Sources/Coda/Core/Plugins 下同名文件，限制包大小、权限和能力，改为内存解包。其余界面与动画在 Unora 实现。未引入 Coda 的第三方音频、歌词、图标和更新组件，未捆绑外部平台插件。
