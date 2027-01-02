# Unora Android 开发交接

## 2027-01-02 · 1.0.0 Build 1 · 测试分支

1. Android 包名 `app.unora.music`，最低 Android 8.0（API 26），compile / target SDK 36。测试版与 iOS 正式版 1.3.0 Build 122、iOS 预发布 1.5.0 Build 133 独立。
2. 分支 [feature/android-native](https://github.com/yann359/Unora/tree/feature/android-native)，起点 897acd7。01c6389 引入工程和 JNI，02c5335 修复 SDK 路径，28f2f1c 引入界面、媒体、资料库与验收流程。dfdde57 改用内存配置、串行更新登录会话并排除自动数据迁移。4c96791 和 6eb6387 复用原签名包迭代自动化，ddeefac 修复上一首和恢复状态。无合并主分支、无发版、无 Android 标签。
3. 根目录 `android/` 内的 Kotlin 原生工程共享仓库根 Go 模块。入口和边界见下文。
4. 目标为可安装、可搜索、可后台播放和恢复资料库的ARM64 和通用两种测试包，优先验证 ARM64 安装包内容和 x86_64 模拟器。
5. 功能范围与已知限制见下。沿用 AGPL-3.0、原项目署名及 Unora 图标。第三方许可由 `notices.py` 从实际依赖收集。
6. 待真机确认各平台逐曲许可、扫码、耳机和来电。需要平台开发者资质的 Apple Music 订阅与 Spotify 账号未接入。
7. 独立临时测试证书，每次云构建可能不同。升级或换签前先备份。仅在系统提示签名冲突且确认数据已妥善保存后才考虑卸载，卸载会清除私有数据。
8. 本地 Windows 验证 Go 1.26.1 四包回归、桥接、Gradle Debug / Release Kotlin 编译及 5 个 JVM 测试。公开接口一次查询返回 25 首、推荐 60 个、榜单 102 个，搜索两源未响应。dfdde57 重跑公开抽样返回 59 首、60 个歌单、102 个榜单，一个来源未响应。Go vet 和 Android 桥接测试通过。本机 Release Lint 0 错误 24 警告（含依赖版本、资源和 Kotlin 建议）。其他时段或地区可能为空。真机授权未测。
9. 根目录用 `git rev-parse --show-toplevel` 获取，`git worktree list` 无独立工作树。编译缓存和桌面安装包不入库，见相邻目录 `../outputs/android/`。
10. 在根目录先检查 `git status -sb`、`git log -5 --oneline`。如需改动 iOS 以外的共享代码，先单独复测 Go 层。本分支的发布开关保持关闭。

## 安装包核验

[Actions 安装包](https://github.com/yann359/Unora/actions/runs/53291823234/artifacts/18463920263) 由 [ddeefac](https://github.com/yann359/Unora/commit/ddeefac8b7420cacf705fe6d57cb23356a22d25a) 编译。远端包下载后通过 apksigner、aapt、ZIP、SHA-256 及 ABI 核对。通用包内 12 个共享库的 ELF 加载段对齐均为 16384 字节，保留第三方许可。

| APK | 字节 | SHA-256 |
| --- | ---: | --- |
| Unora-Android-v1.0.0-Build1-arm64-v8a.apk | 11940374 | `163c16e32a7588e194327b0b34588b6550ec36a60ea62a0fd55aeca0f1563d1a` |
| Unora-Android-v1.0.0-Build1-universal.apk | 41664424 | `02f3417d9c03fbbde6ea6ebb7f80965fe2f095a2d19ecdde96f10c4370c3ad89` |

签名为 CI 临时 Android Debug 证书，应用为 R8 精简且不可调试的 Release 构建。两个 APK 使用同一证书，指纹 SHA-256 为 `456715c3dbb36ec5ac5aa700e8ac5a089a73328f599da33ec5f695f02eac9a69`。与前几次 CI 产物证书不同，私钥不随包交付。

## 最终设备验证

[构建任务](https://github.com/yann359/Unora/actions/runs/53291823234) 的 build 成功，最初设备脚本把系统蓝牙断开状态当作应用状态，因此该运行整体显示失败。8686f39 和 5091f09 仅修改验收与交接。通过 [同包复验](https://github.com/yann359/Unora/actions/runs/53293335336) 和 [原始运行截图](https://github.com/yann359/Unora/actions/runs/53293335336/artifacts/18463542931) 核实最终结果。复验校验了构建源码差异及两个 APK 的摘要。

- Android 15 AOSP、x86_64，安装通用包。启动、发现和真实公开搜索通过，搜索首屏可见 8 项，部分来源未响应。播放验收使用两段本地 PCM WAV 测试信号及单独导入的本地 LRC，模拟器关闭了音频输出，依据 Media3 状态、曲名与播放位置核验。
- 迷你播放器展开、收藏、歌单保存、队列、应用和系统上下首、系统暂停恢复、系统快捷媒体面板、后台与息屏播放通过。点击歌词跳至一分钟，强停重启后 app.unora.music 为 PAUSED、60000 毫秒，界面保持 1:00，无自动播放。收藏与自建歌单仍在，深色模式可见。关闭模拟器 Wi-Fi 和移动数据后本地继续播放。无应用崩溃记录。
- 未验证受权在线歌曲的实际出声、在线流中断恢复、ARM64 真机安装、物理锁屏与耳机、电话中断、刷新率或内存泄漏。逐字格式仅有单元测试，平台实曲与翻译覆盖率待验。模拟器关闭动画，不能证明实际动画帧率。
- 本机包、构建提交源码归档、12 张图的预览与 ZIP 均位于 `../outputs/android/53291823234/`。最终复测原图位于 `../outputs/android/53293335336/review/`。Artifacts 保留期 60 天，过期后需重新编译并注意证书变更。

## 实现和数据流

- [首轮 APK 验收](https://github.com/yann359/Unora/actions/runs/53288764158) 在 Android 15 x86_64 上安装成功，启动时 Go 线程触发 SIGSYS（Linux lstat）。此轮 APK 作废。Android 配置留给 DataStore，Go 连接器只在内存加载默认设置，不使用桌面 settings.db 文件。
- [第二轮安装与发现](https://github.com/yann359/Unora/actions/runs/53289835262) 成功，自动化被 Pixel Launcher 弹窗遮挡。[同包复验](https://github.com/yann359/Unora/actions/runs/53290670860) 到达切歌。[再验](https://github.com/yann359/Unora/actions/runs/53291131614) 发现上一首实际回到本曲开头，强杀后仅恢复队列时第一条媒体会话报告 ERROR。ddeefac 改为始终优先前一首，恢复本地文件时先 prepare 并保持暂停。系统切歌增加元数据断言，同时校验恢复位置和状态。
- 本仓库原有的 `desktop_app/android/org/gioui` 是旧 Gio 和网页桥。参考 [上游 848e9e3](https://github.com/guohuiyuan/go-music-dl/tree/848e9e37a952917780b3d75d79c01666fabf5bc3/desktop_app/android) 的 Gradle Wrapper、NDK 交叉编译、JNI 和媒体服务生命周期。上游新版仍以网页承载交互，使用另一版 music-lib。本分支固定 Unora 自己的 go.mod 和原生适配层。
- `android/backend/` 用 c-shared 将 allowlist 内的命令桥接到 `internal/web/native_client.go` 和 `native_playback.go`。UTF-8 字节传输，不开端口、不加载 WebView、不执行远程脚本。网络与解析在工作线程，取消沿请求编号传播。部分旧提供方没有原生取消，在受限并发池内完成后丢弃结果。
- `android/app/src/main/java/app/unora/music/` 下，MainActivity 和 Browse 提供暖白/深墨色界面与四页导航。MusicModel 协调发现、聚合搜索和详情。Catalog 读取平台能力，Library 用 DataStore 保存历史、收藏、歌单、偏好和暂停恢复点。MediaStore 按需请求读取音频权限。Profile 处理设置及扫码会话。
- PlaybackService 独占 ExoPlayer 和 MediaSession，Media3 在加载线程解析每曲 URL。播放器和通知控制同一实例。切后台由媒体服务接管，音频焦点与断开耳机交给 Media3。首次启动和强杀恢复均不自动播放。Player 和 Lyrics 负责封面过渡、高亮、歌词跟随与拖动。API 31 以上且非低内存设备启用封面模糊和慢速移动，其他设备使用静态取色。悬浮栏以半透明材质近似玻璃。
- 本地歌曲使用媒体编号，不复制音频。播放器点封面可选择本地 LRC。备份通过系统文档选择器导出在线曲目的身份和展示信息、歌单及历史，省略账号、曲目附加参数和本地音频；恢复按列表合并去重，不覆盖本地偏好。部分歌曲需重新搜索以补齐平台专用字段。备份包含听歌记录，请妥善保管。

## 平台和播放边界

| 平台 | 本版入口与限制 |
| --- | --- |
| 网易云、酷狗、汽水、Bilibili | 按 Go 注册结果提供检索与详情，Coda 增强模式扫码，个人歌单只在适配器支持时显示。扫码完成不推断会员。 |
| QQ、酷我、咪咕、5sing、Jamendo、JOOX、千千 | 按各自接口提供公开内容。歌单、专辑、榜单、歌词等能力不同，未提供新的账号登录。 |
| Apple Music | 目录及平台授权试听，不支持订阅整曲。 |
| Spotify | 保留 Go 适配器，官方授权未配置，跳过在线搜索。 |
| 本地音乐 | 读取 Android 媒体库。播放用户获准访问且系统可解码的音频。 |

搜索分页对已经返回的聚合结果每次展示 25 条。推荐专辑来自热门歌曲中真实返回的专辑编号。在线音质只在可选多轨时使用网络偏好。单一流不转码，不能保证无损。仅传递必要的来源请求头，不向 CDN 传账号凭据。播放器不实现 DRM 解密、自动越权换源或持久音频下载。账号仅保存在进程内。没有移植 iOS Keychain、多账号备份、远程插件安装或 MusicKit。

## 重建、升级与验收

1. 在 Linux 上准备 JDK 17、Go 1.26.1、Python 3、Android SDK 和 NDK 28.2.13676358。将 `ANDROID_HOME` 指向 SDK，确认 `ANDROID_NDK_HOME` 对应同一 NDK。SDK 组件和命令以 [独立工作流](.github/workflows/android-native.yml) 为准。
2. 在仓库根目录运行以下命令。只用 Gradle 不会自动编译 Go 共享库。

```sh
go test ./android/backend ./core ./internal/web ./internal/spotify ./internal/appshell
cd android
./native.sh
export GITHUB_SHA=$(git rev-parse HEAD)
./gradlew testDebugUnitTest lintRelease assembleRelease
python3 package.py
```

3. `android/dist` 包含两个安装包、证书指纹、构建提交、许可及校验和。运行 `sha256sum -c *.sha256` 核对。小米 8 优先 arm64-v8a，模拟器用 universal。安装可用系统安装器，或连接已授权的设备运行 `adb install -r 文件名.apk`。两个包共用包名和同一轮证书，只需装一个。
4. 工作流由开发分支的 Android 文件改动、独立 android-v* 标签或 workflow_dispatch 触发。GitHub 的手动运行入口需要工作流存在于默认分支。当前不改默认分支。开发分支需要只重跑设备脚本时，使用提交主题 `test(android): replay 运行ID 简短说明`。任务会回读指定 Artifact、逐包验证 SHA-256，拒绝在 android/（smoke.py 除外）、core、internal、go.mod 或 go.sum 与编译提交不一致时安装。只对显式开启 ANDROID_PRERELEASE 且匹配版本的标签创建非 Latest 预发布，本次不启用。
5. 后续更新 `android/app/build.gradle.kts` 的 versionName 与 versionCode。使用相同包名和证书、递增 Build 才能可靠覆盖升级。正式发布前单独配置可持续保管的 Android 签名、验证更新路径，切勿提交密钥或复用 iOS 配置。
6. `smoke.py` 仅限空白 CI 模拟器，会创建测试文件、修改模拟器显示设置和执行强制停止。测试音频是现生成的两段单频信号，测试时间轴随脚本创建，均不会打入 APK。屏幕关闭与锁屏按钮、媒体键与真实蓝牙设备要分开测试。

### 真机待验

- 小米 8 等旧机检查低内存降级、播放页切换和返回、弱网恢复以及长时间息屏。小米、华为、OPPO、vivo 均先以默认电池策略测试被回收场景，不主动拉起保活或申请白名单。
- 分别验证来电中断、蓝牙断开、锁屏暂停和切歌、系统输出切换、网络漫游和用户主动暂停后不自启。
- 用本人获得许可的曲目与平台账号逐项核实播放、试听时长、双语歌词、会员和授权失效。补做 Android 8 与 Android 17、高刷帧率及泄漏分析。
