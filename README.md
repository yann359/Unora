<img src="ios/MusicDL/Assets.xcassets/UnoraIcon.appiconset/Unora-Default.png" width="84" alt="Unora 图标">

# Unora

**Music without boundaries. 音乐，不设边界。**

Unora 是一个独立维护的开源音乐客户端。iPhone 上可以从发现页进入真实歌单，在一个搜索框内查歌曲、专辑和歌单，再把来自不同来源的内容整理进自己的音乐库。

[English](README.en.md) · [下载最新稳定版](https://github.com/yann359/Unora/releases/latest) · [历史版本](https://github.com/yann359/Unora/releases) · [开发状态](PROJECT_STATUS.md) · [更新记录](CHANGELOG.md)

## 产品截图

<p>
  <img src="docs/brand/screenshots/search.png" width="240" alt="搜索">
  <img src="docs/brand/screenshots/library.png" width="240" alt="音乐库">
  <img src="docs/brand/screenshots/profile.png" width="240" alt="我的">
  <img src="docs/brand/screenshots/player-dark.png" width="240" alt="深色播放器">
</p>

iPhone 17 Pro Max 模拟器，Unora 1.0.0 · Build 102。更多验证页面见[模拟器报告](https://github.com/yann359/Unora/actions/runs/46599756049)。 深色播放器画面使用随测试生成的封面和虚构曲目。

## 在 iPhone 上使用

1. 从 Release 下载版本对应的 IPA。新版本采用 `Unora-v版本-Build编号.ipa`，并附 SHA-256、对应提交源码和第三方许可证。
2. 在 SideStore 或兼容的个人签名工具中选择这个 IPA，完成签名后安装。更新旧版时先备份，并使用原签名身份。最低系统版本为 iOS 18。
3. 使用「发现」浏览歌单，或在「搜索」中选择内容类型和音源。打开「我的」可管理账号、外观和本地数据。

## 音乐与资料库

支持网易云、Apple Music、QQ、汽水、酷狗、Spotify、酷我、咪咕、5sing、Jamendo、JOOX、千千和 Bilibili，另保留本地音乐。各平台支持的结果类型、登录方式、地区和播放权限不同。来源没有返回推荐时，发现页会显示实际状态。

支持播放队列、歌词、后台音频、系统媒体控制、自建歌单和文件/文本导入。平台账号和资料权限参见[账号连接矩阵](docs/music-account-connection-matrix.md)。系统灵动岛由 iOS 管理，设备侧验收见[测试记录](PROJECT_STATUS.md)。

## 本地构建

macOS、Xcode 26 或更新版本、iPhoneOS SDK、Go 1.26.1、XcodeGen 和 Python 3 就绪后，在仓库根目录运行：

```sh
bash ios/scripts/package.sh
```

输出为 `Unora-v版本-Build编号.ipa`。SwiftUI 项目由 `ios/project.yml` 生成，通过 C 接口复用 Go 音源、SQLite 和歌单服务。维护者推送 `ios-vX.Y.Z` 标签后，原生 iOS 工作流在包体验证与模拟器测试通过后创建 Release。Web、桌面、Android 和 TUI 的源码也随仓库提供。[原跨平台构建指南](https://github.com/yann359/go-music-dl/blob/9a714866b9f44a83029332add6536964d36dca49/README.md)

## 开源

基于 guohuiyuan/go-music-dl 及既有原生 iOS 客户端。软件以 GNU AGPL v3 许可发布。音乐、歌词、封面及平台服务适用各自的版权和服务条款。[许可证](LICENSE) · [第三方署名](THIRD_PARTY_NOTICES.md) · [安全反馈](SECURITY.md) · [品牌设计](docs/brand/design.md)
