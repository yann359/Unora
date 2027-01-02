# Unora 开发交接

## 2027-01-02 · Android 1.0.0 Build 1 · APK 测试交付

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，记录时 HEAD 与远端均为 5091f09（AOSP 启动器兼容），仅三份交接文档待提交。构建 ddeefac8b7420cacf705fe6d57cb23356a22d25a，应用源码未再变化。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 独立分支交付 Android APK 与真实截图，不更新现有 Release。
5. [Actions 测试包](https://github.com/yann359/Unora/actions/runs/53291823234/artifacts/18463920263) 回读通过。ARM64 11940374 字节，通用 41664424 字节，测试证书与哈希、架构和升级步骤见 [ANDROID_STATUS.md](ANDROID_STATUS.md)。同目录 ../outputs/android/53291823234/ 内含源码 ZIP 与 12 张原图预览。
6. 真机、授权在线实曲、网络中断恢复、通话、耳机、帧率与泄漏仍待验。
7. 原设备检查误读 com.android.bluetooth 的 ERROR。改为核对应用包名后确认 app.unora.music 暂停于 60000 毫秒。云端临时签名不保证下一轮可覆盖安装。
8. [同包复验通过](https://github.com/yann359/Unora/actions/runs/53293335336) Android 15 x86_64 通用包启动，公开搜索可见 8 项，部分来源失败。真实本地 WAV、歌词定位、系统媒体控制、息屏、歌单收藏、深色、断网本地播放和重启通过。未实测真人授权。Go 四包、桥接、vet、5 项 JVM、Lint 零错误，24 个警告。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 从 ANDROID_STATUS.md 与 git log -3 --oneline 接续，等待用户体验。请勿合并主分支或创建正式发布。

## 2027-01-02 · Android 阶段十二 · 隔离系统启动器弹窗

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，8686f39（按包名检查恢复状态）同步，Android 测试脚本、两份交接与更新记录本地在改。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 让模拟器冷启动时只处理系统启动器的等待弹窗。
5. 保持应用构建 ddeefac 不变，兼容 AOSP 启动器 Quickstep 弹窗。在暂停后操作歌词，以排除滚动中的坐标漂移。
6. 再次检查应用恢复会话和断网播放。
7. [模拟器运行](https://github.com/yann359/Unora/actions/runs/53293017131) Quickstep 无响应弹窗阻塞首个控件，已确认截图中的 Unora 正常显示推荐结果。
8. 无新增业务验收，模拟器启动成功但自动化受阻。公开接口和真机授权无新增。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 重跑来源 53291823234 并核对摘要。

## 2027-01-02 · Android 阶段十一 · 修复后验收

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，ddeefac（系统切歌与本地恢复）已同步。smoke.py、CHANGELOG.md 与本交接在本地。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 验证真实恢复状态、歌词定位与断网。
5. [新包](https://github.com/yann359/Unora/actions/runs/53291823234) 两个签名包已回读，应用内及系统上一首、下一首按曲名核对通过。
6. 需要同包复测重启流程。
7. 旧脚本对系统第一条 PlaybackState 断言失败，需按包名区分并观察播放器实际显示。
8. Android 15 通过安装、搜索、播放、切歌、后台和息屏。重启后第一条会话状态 ERROR，归属待核。未新增公开接口和真实账号测试。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 只改脚本重跑 53291823234 的包，保留暂停和位置断言。

## 2027-01-02 · Android 阶段十 · 对照系统媒体状态

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，6eb6387（同包系统控制测试）同步。PlaybackService.kt、smoke.py、CHANGELOG.md 草稿与交接待提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 让系统上一首和暂停恢复行为符合预期。
5. [Android 15 复测](https://github.com/yann359/Unora/actions/runs/53291131614) 脚本通过，但检查明细发现系统 previous 实际回到同一首开头，恢复时有 ERROR。修正 Media3 previous 阈值并在恢复本地曲目时 prepare 后保持暂停。加强断言，比较曲名与位置。
6. 需构建新签名包并重新验收。
7. 旧脚本只检查 PLAYING，未比较实际曲名，旧通知截图只显示桌面。真机蓝牙未验。
8. dfdde57 的通用包通过模拟器实际界面切歌、系统暂停恢复与下一首、后台、息屏、本地歌词点击到 10000 毫秒、重启未自播、歌单与收藏保留。公开搜索屏幕可见 9 条。真机授权未测。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 本地增量校验后仅推送 Android 播放修复，等待新包和设备任务。

## 2027-01-02 · Android 阶段九 · 真实播放

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，4c96791（AOSP 验收）已同步。应用仍为 dfdde57，smoke.py 与文档待提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 复核上一首及后台场景。
5. [原包复测](https://github.com/yann359/Unora/actions/runs/53290670860) 通过应用源码比较及包摘要。7 张 Android 15 原始截图在 ../outputs/android/53290670860/review/。
6. 继续复测系统命令、歌词、息屏和重启。
7. 前台注入按键 88 后未检测到第一首，仍显示第二首，脚本在此停止。改为分别检查应用按钮和系统媒体会话。
8. 模拟器已安装、启动，公开搜索 9 行可见结果，收藏、展开、队列可操作，两段 WAV 都进入 PLAYING，未检测到崩溃。无真人授权。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 原包不重编，运行 test(android) replay 脚本核对。

## 2027-01-02 · Android 阶段八 · 安装后复测

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，dfdde57（内存配置和会话互斥）已同步，工作流、smoke.py 和交接待提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 验证原签名包，通过重用 Artifact 节省编译。
5. [修复版](https://github.com/yann359/Unora/actions/runs/53289835262) 产物 18461928565 已回读，校验两包的签名、版本、哈希、12 个共享库 16 KB 对齐及署名。
6. 模拟器需复测播放。
7. Android 15 x86_64 已安装并显示真实发现结果。Pixel Launcher 无响应弹窗挡住导航，首次操作脚本失败。切换 AOSP 镜像并取消启动时变更分辨率。
8. Go vet、桥接、公开抽样 59 首、60 歌单、102 榜单，一个搜索来源报错。模拟器未再触发启动 SIGSYS。真机未测。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 复测任务会强制检查应用源码未变并校验同一 APK。只重试界面测试。

## 2027-01-02 · Android 阶段七 · 修复模拟器启动

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，28f2f1c 同步，android/backend、Kotlin 应用、资源、smoke.py 及交接待提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 解决 Android 15 x86_64 冷启动崩溃，保证签名包实际运行。
5. 移除 Android 对桌面设置文件的依赖，Go 默认配置使用内存 SQLite，用户数据仍归 DataStore。增加内存模式测试、扫码切换互斥、最先返回的搜索先展示、队列顺序写入、备份排除和自适应图标。
6. 等待新包和模拟器复测。
7. [首轮验收](https://github.com/yann359/Unora/actions/runs/53288764158) 安装成功，启动后 Go 线程因 SIGSYS 系统调用 6 退出，已定位到 Linux 文件查询路径。该轮禁止交付。
8. 本机 Go 门禁和内存配置通过，自适应图标目录增量链接一度失败，恢复 v26 目录后资源、五项测试及 lint 0 错误通过。未重测真机和公开接口。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 推送后核对新的 APK，特别检查 x86_64 沙盒中目录初始化与切歌。

## 2027-01-02 · Android 阶段六 · 签名与回读

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，远端 28f2f1c（媒体与界面），本地改动为 Catalog、MusicModel、Profile、清单和资源、ANDROID_STATUS.md 以及本交接。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 验证签名完整性，收集模拟器截图。
5. [首次 APK](https://github.com/yann359/Unora/actions/runs/53288764158) 从 Artifact 18461829631 下载并核对，两个包同轮临时测试证书，arm64 11935374 字节、通用 41660124 字节。后续分支改动不在此包。
6. 等待模拟器。新增加载顺序、会话互斥及隐私规则待重打。
7. 不把第一轮包与最终测试包混装，证书每次变化。
8. 本地再次验签 v2、压缩完整性、SHA-256、版本和 ABI 通过。首轮 lint 0 错误 25 警告，修改后编译、lint 0 错误 26 警告和五项测试通过。未新增公开接口和真机验收。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 核对运行 53288764158 的 Review，有缺陷则先修复后重测。

## 2027-01-02 · Android 阶段五 · 首轮 APK 验收

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，02c5335（SDK 定位）同步。android/app、脚本、Android 工作流和进度在本地待提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 编译签名两个 APK 并以真实系统界面验证。
5. Profile 已接入内存会话、备份、设置与许可。CI 验包、摘要、Android 15 模拟器操作与截图脚本就绪。
6. 等待签名包、模拟器和 lint。
7. AGP 9 本工程仅注册 testDebugUnitTest，已改用该任务，另行编译 Release。
8. 本机 Debug 与 Release Kotlin 编译、5 项 JVM 测试、Python 与 YAML 语法通过。暂无新增接口或设备证据，真人授权未测。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 在分支推送后检查 Actions 的 build 及 Review，不打标签。

## 2027-01-02 · Android 阶段四 · 媒体和界面

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，02c5335（定位 SDK）已推送，android/app/src 内新 Kotlin 文件、单测和本记录未提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 服务独占播放器，恢复队列后保持暂停，支持真实时间轴。
5. Catalog、Library、MusicModel、PlaybackService、MainActivity、Browse、Lyrics、Player 及 TestLyrics 已写入，使用 MediaStore 和 DataStore，不外发账号。
6. 设置和授权界面、测试、打包和模拟器待做。
7. 首次本机增量编译早于 MainActivity，出现未解析入口，待补全并复测。
8. [Ubuntu 预检](https://github.com/yann359/Unora/actions/runs/53287555747) Go、四架构、许可、依赖通过，尚无 APK。接口沿用阶段二，模拟器、真机授权未测。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 完成 Profile 与 Options，运行 Gradle testReleaseUnitTest，添加模拟器操作脚本。

## 2027-01-02 · Android 阶段三 · Ubuntu 环境

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，远端与本地 01c6389（工程和 JNI），本地 Catalog.kt、Library.kt 与文档在改。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 先验证多架构工具链，避免在完整打包后发现编译环境错误。
5. 完成公开目录和 DataStore 草稿。
6. 修复 SDK 路径后复测，播放器和页面进行中。
7. Ubuntu PATH 没有 sdkmanager，改用 ANDROID_HOME 下命令行工具绝对路径。
8. [首次预检](https://github.com/yann359/Unora/actions/runs/53287377493) 退出 127，未编译。未新增模拟器、接口和真机授权测试。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 在根目录修复 .github/workflows/android-native.yml 并继续开发。

## 2027-01-02 · Android 阶段二 · 原生桥接

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，897acd7（Build 133 交接），新建 android/ 和进度文档未提交，尚未推送。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 在 Android 沙盒内直接复用 13 个平台的现有实现。
5. android/backend 提供受限的字节接口和取消操作，原样保留平台返回的鉴权边界。完成 Gradle 工程与四架构交叉编译脚本。
6. 待执行交叉编译、Kotlin UI 及模拟器验收。
7. 公开服务波动。初次抽样程序把 kind 错当成数组，已修正。三源英文查询一轮未返回歌曲。
8. 本机 Go 1.26.1 四包、桥接门禁通过。UNORA_METADATA=1 六源中文搜索 25 首、两源报错，推荐 60、榜单 102。模拟器和真机授权未测。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 运行 android/native.sh 并编译 Compose。禁止混入旧 APK 签名。

## 2027-01-02 · Android 阶段一 · 选型

1. Android 1.0.0 Build 1 测试版，iOS Latest 1.3.0 Build 122，测试版 1.5.0 Build 133。
2. feature/android-native，从与远端一致的 897acd7（Build 133 交接）创建，远端无同名分支，仅本交接未提交。
3. android/ 原生 Compose → JNI → Go NativeClientRequest 和 NativePlaybackAsset，单个 Media3 服务。保留 iOS、签名和现有用户资料。
4. 独立交付 Android APK 与 Actions 回归。
5. 核对正式标签 df87f90、测试 fcb982a、最新 iOS 设计及截图，比较旧 Gio 与上游 848e9e3。采用上游 JNI 构建思路，禁用 WebView、监听端口和外部脚本。
6. 桥接、界面、构建和模拟器待做。
7. 本机没有现成 Android 工具链。平台访问受授权和地区限制。
8. 模拟器、公开接口、真机授权均未测，无构建。
9. 用 git rev-parse --show-toplevel 定位根目录，独立工作树无。工具和产物置于相邻 ../.tools/and、../outputs/android，均不提交。
10. 从 android/backend 开始，工作流只发 Artifact，不创建发布。

## 2026-12-27 · Unora 1.5.0 Build 133 · 原生插件与增强账号测试版

[测试预发布](https://github.com/yann359/Unora/releases/tag/build-133) · [自行签名 IPA](https://github.com/yann359/Unora/releases/download/build-133/Unora-v1.5.0-Build133.ipa) · [Actions](https://github.com/yann359/Unora/actions/runs/52035654125) · [功能与权限矩阵](docs/music-account-connection-matrix.md)

1. **版本和 Build**　1.5.0 Build 133，标签 build-133。保留 1.4.1 Build 130 及历史包，正式 Latest 仍是 ios-v1.3.0 Build 122。
2. **Git**　feature/ios-native-plugins-1.5.0，记录时 HEAD 与远程为 fcb982a（主动播放、卡片与钥匙串回归），完整构建提交 fcb982abc0f9b814981fd838f5c36a79fb430947。此次交接与 CHANGELOG 待文档提交，后续 git log -1 核实。未合并主线。
3. **架构**　SwiftUI 双模式，原生服务从 GoBridge 返回真实能力，经 NativePlatformPlugin、NativeClient 和 MusicAccounts 调度。凭据保存在设备专属 Keychain，离线插件无凭据权限。保留原账号与资料库、AVQueuePlayer、Build 130 恢复链和逐字歌词。
4. **目标**　增强模式的原生平台、独立账号界面与授权、可信索引及安装流程。经典模式保留原有入口与行为。
5. **已交付**　13 个既有平台按能力注册，账号卡片、登录 Sheet、资料和会员按证据展示、同设备授权副本、切换、停用、服务健康检测、公开索引及按需包体校验。特定 Raw 临时传输错误可经同仓库 Contents 重试一次。内置插件随宿主，离线目录可单独升级回退。增强账号页上滑可到四个操作入口。
6. **待办**　逐平台真机扫码与 App 回跳、系统及网页授权、真实会员、账号切换和后台播放验收。检查深色、大字号和动画。Apple 不复制账号，跨设备备份未提供。
7. **已知边界**　包内 Spotify 应用标识和 Apple 网页中转地址为空。MusicKit 需匹配签名和权限。QQ、酷我未开放新登录，YouTube Music 未接入。酷狗歌单可读不代表身份已验证。外部 Coda 网络脚本不可执行；未确认整体移植许可。平台收藏不做双向写入。
8. **验证**　Go 四包测试和 vet、Node 6 项、验包脚本 7 项通过。Xcode 26.6、iPhone 17 Pro Max 模拟器 128 项 XCTest、4 项 UI 测试均通过，零跳过。覆盖真实索引增删、离线模板生命周期、设备钥匙串测试值隔离、扫码超时与取消判断、受控 OAuth、经典账号入口、合成音频播放中切换及暂停、播放恢复与歌词。四个扫码平台仅实测公开登录码创建，未使用真人账号。七个附件摘要通过，405 个源码文件一致。匿名回读 IPA 14,981,276 字节，arm64、iOS 18.0、后台 audio、com.guohuiyuan.musicdl.nativedesign、未签名、版本及提交一致，SHA-256 为 7bfefc07107622ebc04ec47de845cff55a3fb1b8801ccd40adc2418bfaa8c383。
9. **位置**　当前工作目录为 git rev-parse --show-toplevel 所示仓库根目录。git worktree list 仅当前分支，独立工作树无。包在 ../outputs/unora/52035654125/，四张原图在其 review/ 子目录。其他设备请从 Release 和 Actions 获取。
10. **续接**　先对照 git status -sb、git log -3 --oneline、git rev-parse build-133，确认交接后的提交。按 docs/music-account-connection-matrix.md 检查真实授权，签名须保留 Bundle ID 与访问组。勿删除已有数据、覆盖正式包或把模拟结果当成真机成功。

## 2026-12-27 · 1.5.0 阶段九 · 模拟器验收通过

1. 1.5.0 Build 133，正式 Latest 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0，远程构建 fcb982a，当前仅进度文档未提交。
3. SwiftUI 真实启动 → 账号、平台、设备专属钥匙串 → GoBridge，AVQueuePlayer 继续播放。
4. 复核 132 失败和跳过项，检查四张截图。
5. Xcode 26.6、iPhone 17 Pro Max 模拟器。切换后同一播放项继续推进、手动暂停保持，按账号和平台隔离的测试钥匙串写读与删除通过。查看了未登录状态的四张截图，无私人信息。
6. 待预发布与匿名下载验证。
7. 无真人授权。相册识别、官方 App 接管、会员显示、跨账号重授权、真机锁屏、深色和辅助字号仍需实测。
8. [Actions](https://github.com/yann359/Unora/actions/runs/52035654125) 128 原生 + 4 UI 通过，零失败零跳过。真实索引持久化、离线插件更新回退、扫码时效、经典入口、歌词与播放恢复通过。OAuth 采用受控测试，公开二维码见阶段五。
9. 仓库根目录，独立工作树无。四张原图在 ../outputs/unora/52035654125/review/。
10. 以 fcb982a 为目标提交创建 build-133 预发布，附七个文件并检查各自的摘要，禁止设为 Latest。

## 2026-12-27 · 1.5.0 阶段八 · Build 133 原生编译

1. 1.5.0 测试 Build 133，正式版 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0，fcb982a（主动播放、卡片与钥匙串测试）已推送。只有本交接待提交。
3. 13 个现有平台、原生增强账号界面及受限插件目录，保留 130 播放链路。
4. 验证修正后的构建，等待模拟器。
5. 设备包逐项核验完成，[构建 133](https://github.com/yann359/Unora/actions/runs/52035654125)。405 个源码文件均与构建提交一致。
6. 待查 XCTest、UI 报告及截图后决定发布。
7. Spotify 和 Apple 网页中转未预配置。真机授权未测。
8. arm64、iOS 18.0、后台 audio、无签名、原包名与 1.5.0/133 匹配。14,981,276 字节。SHA-256 为 7bfefc07107622ebc04ec47de845cff55a3fb1b8801ccd40adc2418bfaa8c383。公开扫码结果见阶段五。
9. 当前目录仓库根目录，独立工作树无。产物位于 ../outputs/unora/52035654125/。
10. 从 52035654125 日志检查每项测试及跳过理由。保持正式 Latest 和历史包原状。

## 2026-12-27 · 1.5.0 阶段七 · 修正模拟器用例

1. Build 132 未发布，下一次为 133，正式版仍 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0，已推送 6896fed。测试、工作流、工程号和文档修改待提交。
3. 原播放器 queue 仅准备播放项，play 才启动时钟。应用行为不调整。
4. 让切换测试先进入实际播放，再检查切换后时间继续推进、队列和手动暂停保持。
5. 修正测试前提，模拟器 Debug 使用本地临时签名，设备 IPA 继续无签名。
6. 等待重跑，UI 测试与截图尚未执行。
7. [Build 132](https://github.com/yann359/Unora/actions/runs/52033320740) 原生 128 项，126 通过、1 失败、1 跳过。时钟检查漏掉 play，未签名宿主写入测试钥匙串未完成。
8. Xcode 26.6，iPhone 17 Pro Max 模拟器真实索引添加、持久化和移除通过，离线包生命周期、扫码有效期和原播放回归通过。无新真机结果。
9. 仓库根目录，独立工作树无。132 位于 ../outputs/unora/52033320740/，仅供核对。
10. 推送并 dispatch 新运行，验收前不得发布。

## 2026-12-27 · 1.5.0 阶段六 · Build 132 包体核验

1. 测试 1.5.0 Build 132，正式 Latest 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0 已推送 6896fed，构建同提交。仅交接和账号矩阵未提交。
3. GoBridge + 双模式 SwiftUI + 设备专属 Keychain；原播放器、锁屏和逐字歌词逻辑不变。
4. 校验 [Actions 52033320740](https://github.com/yann359/Unora/actions/runs/52033320740) 原生设备构建，等待独立的模拟器测试。
5. 已下载 Unora-unsigned 并按构建提交逐一比对 405 个源码文件。包体 14,982,561 字节，SHA-256 为 95186d902cd66c985fa26a38931d2e090ce43256000e35df0bd0013ad5971f57。
6. 模拟器用例、四张图、预发布与匿名回读待完成。
7. 包内 Spotify 应用标识、Apple 网页授权中转未配置。真机 MusicKit 要求实际签名方开通对应能力。
8. zip CRC、arm64 Mach-O、未签名、iOS 18.0、后台 audio、com.guohuiyuan.musicdl.nativedesign、1.5.0/132、资源及提交标识核验通过。公开探测见上阶段，真机未测。
9. 根目录开发，无独立工作树。产物在仓库外 ../outputs/unora/52033320740/。
10. 核实最新 jobs、原生与 UI 结果。若未通过不可将此包作为已验收版本。

## 2026-12-27 · 1.5.0 阶段五 · 公开扫码与授权能力矩阵

1. 测试目标 1.5.0 Build 132，正式 Latest 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0 已推送至 6896fed（下载恢复及真实能力复核），待提交本记录和 docs/music-account-connection-matrix.md。
3. 双模式服务共享已授权的底层连接。增强账号状态与授权能力独立，Keychain 保存本机副本。保留原数据与音频引擎。
4. 核实授权入口，区分公开探测、模拟授权和真人验收。
5. 记录九个重点平台及其他五个来源的登录、会员、资料库和播放限制，核对官方 SDK 条件和外部包声明。
6. [构建 132](https://github.com/yann359/Unora/actions/runs/52033320740) 已提交，等待 macOS 运行器，待检查模拟器和包体。
7. 131 由新一轮替换，取消于排队阶段。132 尚未产生测试结论。
8. 四包 Go test -count=1 和 go vet 重跑通过。UNORA_QR_LIVE=1 仅创建网易云、酷狗、汽水、Bilibili 二维码，四者 HTTPS、有效性与平台匹配检查通过。未登录用户账号，未做真机测试。
9. 当前目录仓库根目录，无独立工作树。
10. 从运行 52033320740 的 jobs 和 logs 接续。待验收后发布独立测试包，逐一核对附件、标签和匿名下载。

## 2026-12-27 · 1.5.0 阶段四 · GitHub Raw 恢复与兼容性复核

1. 目标测试 Build 132，正式版 1.3.0 Build 122 不变。
2. feature/ios-native-plugins-1.5.0，e768c40 原生平台与界面已推送。后续下载恢复、资料入口、兼容性、安全校验、测试和本文待提交。
3. SwiftUI 账号入口复用同一模式判断，原生 GoBridge、Keychain、AVQueuePlayer。原生插件不向下载包开放凭据。
4. 处理已观测到的 503，核查各平台实际可用能力。
5. 同仓库同路径的 GitHub Contents 仅用于指定社区源的临时错误，一次备用请求。修正 Spotify 不提供歌词、ZIP 本地头一致性、Apple 恢复与点击竞争。增加真实索引添加与移除测试。
6. 重新调度更新代码，随后验收模拟器、安装包和预发布。
7. [第一次运行](https://github.com/yann359/Unora/actions/runs/52032746734) 等待 macOS 15 近五分钟，无编译结果，新提交改用工作流常规 macOS 26。
8. 公开 Contents 抽样成功，索引与 Raw 一致，9 个目标平台安装包 SHA-256 符合索引。只检查清单与脚本能力声明，未执行外部代码或真人登录。Swift 和真机结果待验证。
9. 仓库根目录，独立工作树无。
10. 从 git log -1 核对构建提交，使用分支 dispatch，不建正式标签。

## 2026-12-27 · 1.5.0 阶段三 · 增强界面与回归用例

1. 1.5.0 测试版待分配 Build，工程预设 131。正式 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0，记录时 HEAD f5369f3，新增服务、界面、测试、工作流和文档待一起提交，尚无同名远程分支。
3. 原生平台目录、独立启用偏好、按账号加密副本、受限离线扩展。经典界面与 Build 130 播放引擎保留。
4. 对齐用户提供的卡片布局，缩短登录路径，验证双模式与账号隔离。
5. 新建 EnhancedAccountsScreen、NativePlatformPlugin，复用扫码、MusicKit 和 Spotify 授权，Keychain 同设备备份，新增模式切换、扫码时效和插件传输测试。
6. 下一阶段推送、原生编译、模拟器和包体检查。
7. 缺外部资格的授权、手机与真实会员状态尚未验证，外部包只支持受限离线入口。
8. 本阶段 Node 音频用例 6/6、Python 验包用例 7/7 和 git diff --check 通过。Go 结果见前段，Swift 未运行。
9. 工作目录仓库根目录，独立工作树无。
10. 对本分支 dispatch ios-native.yml，仅验收账号相关四张图；通过后单独发布 build-N 预发布，保留 Latest。

## 2026-12-27 · 1.5.0 阶段二 · 服务与账号接口

1. 目标 1.5.0，工程预设 131，实际 Build 待 Actions。正式版 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0 基线 f5369f3，分支未推送。本阶段 Swift、Go、工作流与文档未提交。
3. GoBridge 原生目录 → NativePlatformPlugin → NativeClient。增强模式筛选搜索和允许的播放来源，仍由 Build 130 播放器负责恢复。
4. 真实平台能力与离线插件分开，账号身份与平台权限分开。
5. 加入资料响应白名单、按平台请求和限制重定向，会员无明确依据时未知。新增索引地址清洗、独立大小限制、HTTP 诊断。AGENTS 和 CI 已调整。
6. 正在实现卡片、账号管理、测试。待模拟器与 IPA。
7. 第三方远程 JS 未开放。公开包抽样网易云与酷狗返回 HTTP 503，不能推断用户原始失败原因。
8. 新 Go 资料测试初次缺少解析器，补齐后 internal/spotify、internal/web、internal/appshell、core 测试通过，web 与 core vet 通过。未验证真机或真实登录。
9. 仓库根目录，独立工作树无。
10. 接续 EnhancedAccountsScreen 和 PluginScreen。保护旧钥匙串与经典入口，提交前检查 git status。

## 2026-12-27 · 1.5.0 阶段一 · 基线和协议审计

1. 从 1.4.1 测试 Build 130 起步，1.5.0 编号待 Actions。正式版仍是 1.3.0 Build 122。
2. feature/ios-native-plugins-1.5.0 新建自 f5369f3（播放交付记录），与远程 fix/ios-playback-1.4.1 一致，较 build-130 的 14ee059 仅文档变化。新分支未推送，起点干净。
3. SwiftUI 双模式，NativeClient 接 GoBridge，Keychain 凭证，AVQueuePlayer 在线播放。保留旧账号、资料库与逐字歌词。
4. 仅在增强模式提供原生平台插件、账号卡片、授权、备份和兼容性检查。
5. 已核对工作树、历史、GitHub、Coda 插件元数据与参考图，更新 AGENTS 规则和本记录，均待提交。
6. 待开发、回归、真实模拟器截图及预发布。
7. Raw 现场 HTTP 200，索引 13122 字节。原通用报错原因无法反推。第三方脚本权限与离线模板不同，不能直接执行。
8. 上次 Actions 51958688377 成功。本阶段仅公开索引及包抽查，未运行新代码、模拟器、真机或账号授权。
9. 当前目录为仓库根目录（git rev-parse --show-toplevel），独立工作树无。
10. 从 ios/MusicDL/MusicPlugins.swift 和 MusicAccounts.swift 开始，禁止明文转移凭据、重置队列或覆盖 Latest。

## 2026-12-26 · 1.4.1 Build 130 · P0 在线播放稳定性测试版

[测试预发布](https://github.com/yann359/Unora/releases/tag/build-130) · [自行签名 IPA](https://github.com/yann359/Unora/releases/download/build-130/Unora-v1.4.1-Build130.ipa) · [Actions](https://github.com/yann359/Unora/actions/runs/51958688377)

1. **版本与 Build**。1.4.1 Build 130（原生工作流第 30 次运行加 100），测试标签 `build-130`。正式 Latest 仍为 1.3.0 Build 122，`ios-v1.3.0` 指向 `df87f90`。未发布 128、129。
2. **Git 状态**。`fix/ios-playback-1.4.1` 基于 `feature/coda-accounts-and-lyrics` 的 `f07ad4d`。`f208959` 单独保存原有未提交的交接文档。记录时 HEAD、远程修复分支和测试标签均为 `14ee05913b5c72062df02e0a4bf58292a12daf5d`（测试服务根据实际交付字节断流）。交付记录单独提交，除本文件与 CHANGELOG.md 外无待提交修改。未合并到 main。
3. **架构与核心功能**。SwiftUI → AudioEngine → AudioFiles / NativeClient → GoBridge → Go 平台授权与同录音解析 → MediaStream → AVQueuePlayer。需要 Referer 的渐进流经字节代理，其余仍用系统传输。两种服务模式共用播放器、歌词与资料库。
4. **本阶段目标**。从 1.4.0 Build 127 出发，减少解析失败、异常提前结束和误报离线。不得绕过授权、下载整曲、跳歌掩盖错误或用其他版本替代同录音。
5. **已完成修改**。MusicService / AudioModel / NativeClient 将可用平台和失败录音限定在请求内，Go 在直连、搜索候选、缓存映射和新搜索时复核，排除失败 ID，取消后收尾同组探测。MediaStream 校验区间、长度、总长、响应标记并从已交付偏移续传。AudioEngine 按队列项隔离恢复、监听失败与卡顿、检查异常结束，原平台重新解析一次，替代播放项限制为四个。播放器右上角「…」可复制最近一次脱敏诊断。未改数据库、Keychain、应用标识或歌词实现。
6. **未完成任务**。开发、分支推送、模拟器、预发布与匿名下载验收完成。等待真实 iPhone 验证重签、账号恢复、锁屏长播、来电、AirPlay、蓝牙、网络切换及性能。外部插件隔离仍为后续工作。
7. **未解决问题**。无用户可稳定复现的具体录音，不能推算全平台成功率。官方试听、地区、订阅和 Spotify Client ID 限制仍存在。无 Range 的服务只支持顺序播放及有限前缀丢弃，不能保证任意位置拖动。平台标注时长与实际录音差异过大可能触发保守换源。播放结束改为先检查当前项再推进原生队列，需真机确认锁屏衔接和间隔。
8. **测试与构建**。Go 四包关闭缓存通过、go vet 通过，五项针对性用例 50 轮通过。Node 6 项和打包脚本 7 项通过。Xcode 26.3、iPhone 17 Pro Max 模拟器上 122 项原生 XCTest 和 4 项专项 UI 测试通过，覆盖合成 WAV 与受控回环 HTTP 403、断流、精确续传、短分段、拖动、正常结束，以及暂停、换源、失败耗尽和快速切歌。未抽样真实音乐平台公开接口，未做真机授权。七个发布附件已核对，400 个源码文件逐一匹配。匿名下载 14,799,257 字节，ZIP CRC、arm64、iOS 18、后台 audio、无签名、许可、`com.guohuiyuan.musicdl.nativedesign` 和提交标识均通过。SHA-256 为 `3570a163bed0a73a2aa560f0898dbdda5ddf5a9b431b2086d510480de28c4907`。
9. **工作目录与独立工作树**。`%USERPROFILE%/Documents/ChatGPT/apple music/Unora`，当前修复分支，独立工作树无。用 `git worktree list` 核实。已核验包在 `../outputs/unora/51958688377/`，其他机器可从上方测试预发布获取。
10. **下一步与注意事项**。先用 `git status -sb` 和 `git log -1 --oneline` 确认现场。真机测试前备份用户数据并沿用相同签名团队与钥匙串访问组，不卸载旧版。对有整曲授权的曲目依次测试长暂停、锁屏切歌、中途换网、拖动到最后一分钟。失败时复制最近播放诊断，记录平台、发生时间和预期时长，不收集账户、签名 URL 或凭据。

### 阶段进展（新记录在前）

<!-- P0 progress -->
- Build 130 全流程成功。日志显示 Xcode 26.3、iPhone 17 Pro Max 模拟器 122 项原生、4 项专项 UI 均通过，含精确续传及正常结束。准备 build-130 测试预发布，待匿名下载验证。
- Build 130（14ee059）设备编译及独立包体验证通过，400 个源码文件与构建提交一致。arm64、iOS 18、原 Bundle ID、无签名、后台音频、CRC 通过。14,799,257 字节，SHA-256 为 3570a163bed0a73a2aa560f0898dbdda5ddf5a9b431b2086d510480de28c4907。等待 [Actions](https://github.com/yann359/Unora/actions/runs/51958688377) 模拟器测试。
- Build 129 模拟器 122 项中 121 通过。受控 403 刷新、拖动、自然结束均成功，但服务端未观察到预期偏移，禁止交付该包。Build 130 改为测试服务等客户端已向 AVFoundation 实际提交前缀后才断开，再断言下一段来自该精确位置。观测钩子只在 Debug 编译，不修改正式传输策略。
- Build 129 已下载并独立核验。400 个源码文件与 8e6dc2e 一致，设备包 14,799,265 字节，CRC、arm64、iOS 18、后台 audio、无签名、Bundle ID 均正确。SHA-256 为 023b4067483195c2c2287719fff644e740e0812b87d325b95ebe315d47dd7d8a。等待模拟器最终结果。
- 已推送 8e6dc2e，正在执行 [Build 129](https://github.com/yann359/Unora/actions/runs/51956261644)。等待原生 XCTest、专项 UI 及产物校验，不将 128 作为交付版本。
- Build 128 设备编译成功。模拟器 120 个测试中 1 个用例失败、6 条断言，原因是回环测试服务就绪前读到了端口 0。改为监听 ready 后读取有效端口，保留全部断言。新增恢复耗尽后显式重播和单 CDN 离线回归，测试版 1.4.1 目标 Build 129。整曲候选优先核验测试已由失败变为通过，大文件分段上限按大小调整至 128–4096。Go 四包无缓存、go vet、针对性 50 轮通过。
- 加压回归。Build 128 启动后，本机连续重复 TestGlassFallbackUsesActualAudioAndReturnsResolvedRecording 发现并发探测返回后残留任务干扰下一轮。取消后等待同组探测退出并固定请求使用的适配器，五项针对性测试已连跑 50 轮通过，四包 go vet 通过。该增量尚未推送，需新构建。
- 已推送 6e4bced，Build 128 正在运行。见 [Actions](https://github.com/yann359/Unora/actions/runs/51954160868)。本地修复分支跟踪远程同名分支，未触碰 main 和正式发布。
- 播放恢复与测试。基于 3b98c62 加入逐播放项恢复预算、失败/卡顿监听、原源刷新、断网重连与播放器菜单脱敏诊断。工作流复用 Build 127 的专项 UI 范围。Go 四包、Node 6 项、IPA 脚本 7 项本地通过。目标 Build 128，模拟器 HTTP 用例和编译待 Actions。
- 字节传输阶段。MediaStream.swift 引入独立游标，按原始结束位置、声明长度、总长与实体标记核验响应，仅续传缺失区间。分段最多续接 128 次，意外中断最多重试两次。尚待模拟器验证。
- 候选过滤已实现。基于 3133c30 的修复引入请求级允许列表和失败 ID，Go 六项故障分例、录音身份、换源和取消测试已通过。Swift 联调待 CI。
- 回归起点。Go 受控 HTTP 测试 TestRecoveryFiltersEveryRoute 修复前六个分例均失败，涵盖已禁用映射、搜索及候选过滤。已先写 Swift 字节游标与 AVPlayer 通知回归，Windows 无 Xcode，待 Actions 执行。

## 2026-12-26 · 跨账号交接规范

1. **版本与 Build**。开发版 1.4.0 Build 127，未正式发布。最新正式版为 [1.3.0 Build 122](https://github.com/yann359/Unora/releases/tag/ios-v1.3.0)，标签 `ios-v1.3.0` 指向 `df87f90`。
2. **Git 状态**。`feature/coda-accounts-and-lyrics`，记录时 HEAD 为 `f07ad4d`（补充 Build 127 验证结果和待验项），与远程同名分支一致，比远程 `main`（`9b17428`）领先 10 个提交。此时本次三份文档修改仅在本地，未提交、未推送。
3. **架构与核心功能**。iOS 端以 SwiftUI 的 `ios/MusicDL/NativeRoot.swift` 组织页面，`NativeClient.swift` 经 Go 桥接访问音乐服务和资料库。经典与 Coda 增强模式共用 `AudioEngine.swift`、队列和用户资料库。`LyricsPane.swift` 按播放时钟显示逐字歌词，无逐字时间时回退到逐行。
4. **本阶段目标**。让新账号或工作空间仅凭仓库文件和 Git 现场即可定位开发基线、待验项及下一步。
5. **已完成修改**。`AGENTS.md` 增加分阶段记录、十项交接要求、恢复步骤及保密规则。本文件补充当前交接，`CHANGELOG.md` 单列开发规范变更。未改应用、构建流程或版本号。
6. **未完成任务**。规范已写入本地。跨设备共享仍需将文档提交并推送到目标分支。产品侧待真机验证账号恢复、授权、后台播放及性能，外部插件隔离待开发。
7. **未解决问题**。Build 127 未配置 Spotify Client ID，无法直接验证该登录流程。现有插件仅支持受限离线目录。上次检查时 Codex 的 GitHub 插件提示需重新授权，本机 Git 授权可用，换账号后需重新核实。
8. **测试与构建**。本阶段核对了版本配置、Git 工作树、远程分支、正式标签和 GitHub Actions 记录，未重新构建或运行应用测试。[Build 127](https://github.com/yann359/Unora/actions/runs/51767913147) 使用 `6ae769b`，第二次尝试成功。历史模拟器结果为 111 项原生测试和 4 项专项 UI 测试通过。本阶段未抽测音乐平台公开接口，真机授权待验。
9. **工作目录与独立工作树**。当前在 `%USERPROFILE%/Documents/ChatGPT/apple music/Unora` 仓库根目录，使用上述开发分支。独立工作树无。换环境后用 `git rev-parse --show-toplevel` 和 `git worktree list` 定位。
10. **下一步与注意事项**。在仓库根目录运行 `git status -sb` 和 `git log -1 --oneline`，核对分支及三份文档是否已提交。继续 Build 127 验收时，先核对签名团队与钥匙串访问组，保留原有数据，再按 `docs/music-account-connection-matrix.md` 检查真机账号恢复与平台授权。逐项记录结果，不保存凭据。

## 1.4.0 分支测试 · Build 127 · 未正式发布

[分支构建](https://github.com/yann359/Unora/actions/runs/51767913147) · [未签名 IPA 与源码](https://github.com/yann359/Unora/actions/runs/51767913147/artifacts/17843610651) · [界面回归](https://github.com/yann359/Unora/actions/runs/51767913147/artifacts/17842688356)

- 2026-12-25。构建提交 6ae769b91825046ed06989254042c797d3b0368c。重试后 111 项原生测试、4 项专项 UI 测试均通过。iPhone 17 Pro Max 模拟器用合成歌词和静音素材验证暂停拖动，从 0:15 到 0:54 后第三行选中，仍暂停，切歌恢复逐行。覆盖连续切换、保留当前播放项和队列、过期授权模拟、示例插件搜索及回退。仅回归受影响页面。
- 已下载并核对归档摘要、396 个源文件、IPA CRC、arm64、iOS 18、原 Bundle ID、后台 audio、无签名及许可声明。14,767,361 字节，SHA-256 为 1b5adb0627a6180be4df868f635f53711999a3a26d5df41fab0845d8e1acd5c7。IPA Artifact 到期日为 2027-01-24。测试包未设置 Spotify Client ID。
- 歌词优选限于当前曲目、最多两个严格匹配的搜索候选和启用的离线目录。增强模式直接指定歌词来源，不跨平台盲搜。平台停用时禁用旧版全平台自动换源，仍可手动选择已启用平台。参考页按现有能力适配，无私有推荐接口和榜单涨幅。下一步优先做真机账号与授权验证、真机性能测量和外部插件宿主隔离。

Build 126 首次归档通过，111 项原生测试通过。界面测试 3/4 通过，暂停拖动截图停在 0:34，仍正确显示第二句，但手势未达到第三句的 0:45。后续将手势起点与断言绑定到进度条实读值，保留第三句与暂停断言；待定位时同步显示目标，播放器控件保持每秒更新，逐字渲染仍直接读播放时钟。推荐和探索已检查合成素材截图。

基线 9b17428。沿用同一 AudioEngine、Go 授权与资料库，切换时取消查询、隔离响应和失效缓存。经典为默认，增强模式把前两个标签换成推荐和探索。用真实推荐或歌单填充卡片，场景按主题搜索歌单，榜单只显示平台提供的数据。参考 Coda v0.1.7（1e8deb626ff2b2d270bd967a2a9e1c8f674b8c4c）的 iOS 截图、账号、插件与歌词源码。平台实现位于独立 coda-plugins 仓库，未安装。保留原数据库和旧钥匙串，新增可选的设备专属账号副本。

插件仅支持 ios/Examples 中的离线模板。以 JSON 目录和经过审核的固定 JS 入口注册 search@1、lyrics@1、playback.audio@1。只认已导入的本地录音，最终地址由宿主解析，不能借此添加外部音源。手动导入 catalog-1，确认后启用并诊断，再导入 catalog-2 可测试回退。上限 512 KB，目录最多 100 首，独立 JSContext、串行执行、1 秒结果期限，超时丢弃结果，不执行外部任意代码。签名校验不代表作者可信。索引需 HTTPS 直链及包体 SHA-256。

本地检查通过 Go 四包（含强制指定歌词来源回归）、JS 6 项和打包脚本 7 项。两个示例包经过 ZIP CRC 与 Node 搜索、歌词、本地引用调用验证。缺少时长的匹配文件由 AVFoundation 读取时长。最终以分支 Actions 为准。真机待验包括重签覆盖安装与账号恢复、真实授权、锁屏、长播、蓝牙及 AirPlay、内存、帧率和能耗。异常先在「我的」切回经典。未更改 Latest。

## 1.3.0 · Build 122 · 音乐账号连接专项

[正式发布](https://github.com/yann359/Unora/releases/tag/ios-v1.3.0) · [未签名 IPA](https://github.com/yann359/Unora/releases/download/ios-v1.3.0/Unora-v1.3.0-Build122.ipa) · [构建与测试](https://github.com/yann359/Unora/actions/runs/48956186480)

- 标签 ios-v1.3.0 对应 df87f90c9ebbd8312c6694338be29e7b3b97f8a7。Build 121 预检和 Build 122 正式回归均为 107 项原生测试通过，17 项界面测试通过，2 项因模拟器未暴露灵动岛点击和长按而跳过，零失败。
- 已核对归档中 384 个源文件、ZIP CRC、Bundle ID、arm64、iOS 18、系统授权用途说明与回调。包内未设置 Spotify 应用标识或 Apple 浏览器中转地址。Latest 匿名下载 14,412,523 字节，与构建产物的 SHA-256 一致，校验值为 `3006d4603750dac4e85bb2035f18a6ce6822962221f523becfdfbc4bfb67c6c4`。没有真机签名安装和真实账号播放结论。

基于 1.2.0 Build 119 和主线 cbb5408，保留 SwiftUI、原生播放队列、用户库、Bundle ID 与兼容来源。目标是缩短授权路径、验证实权、降低误报及本地凭证泄露风险。未新增公共登录服务，不缓存整曲。

### 方案与实测

- 原生扫码从会自动写库的 Web 路由改为直接调用受限的 Go 适配器。校验来源、HTTPS 主机、时效和当前会话，拒绝空凭证、重复确认和跨会话回包。仅透传必要结果。iOS 优先尝试 Universal Link，平台不接管时提供官方网页与另一设备扫码提示。回到前台继续轮询。需要额外验证时请使用官方客户端，不收集密码和短信验证码。
- iOS 使用设备专属 Keychain 存储兼容会话，SwiftUI 只持有变更指纹。旧版记录在写入并回读成功后按来源和值精确清理，防止旧文件重新导入。只有完全吻合时才移除应用目录的旧 cookies.json。旧备份、未匹配历史数据和 SQLite 已释放页未做物理清除。更换签名团队可能需要重新授权。未接入新的云同步。
- Apple 原生验证地区、个人歌单、资料库歌曲与订阅，歌曲菜单明确选择后再核对曲目 ID 和播放参数，由系统音乐接手。Spotify 保留官方 PKCE、ASWebAuthenticationSession 回调、状态校验和令牌刷新。恢复时遇到 401 尝试一次刷新。登录后分别读取歌单、已收藏歌曲和播放状态。无设备或状态可读都不能证明整曲可播。开发者可使用仓库变量 SPOTIFY_CLIENT_ID 注入自己的公开标识。查验时变量未配置，发行包不能开箱连接 Spotify。
- Windows 实际向四个已接入来源申请二维码，仅检查来源、有效期、HTTPS 和主机，未扫描或授权。网易云 music.163.com、酷狗 h5.kugou.com、汽水 bff-pc.qishui.com、B 站 account.bilibili.com 均返回有效会话。未访问真实用户账号。QQ 缺少自有授权标识，酷我依赖明确返回不支持个人歌单。详见[分平台验证记录](docs/music-account-connection-matrix.md)。
- 本地回归覆盖旧凭证迁移、凭证空值、扫码重放、来源冲突、过期、非允许域名、已有账号和启动。Go 全仓测试及核心 vet、12 项 Node 测试与 7 项 IPA 脚本测试通过。新增 Swift 回归覆盖部分授权、空设备、无订阅不暂停本地播放。下一步需使用同签名真机检查钥匙串升级、单机跳转、扫码确认、登录撤销及订阅播放。

### 上游与许可

核对 [go-music-dl 扫码路由](https://github.com/guohuiyuan/go-music-dl/blob/60d3bc95/internal/web/qr_login.go) 的自动持久化、[Folia 会话仓库](https://github.com/chthollyphile/folia-major/blob/d8f4d9e1/sources/qq/main/qqAuthSessionRepository.cjs) 的加密和过期处理、[QQ 账号会话](https://github.com/yakult-green-tea/qq-music-api/blob/6262cf02/src/services/auth/sessionState.ts) 的身份和状态分离、[汽水桌面桥接](https://github.com/2706521883-lgtm/folia-qishui/blob/main/electron/qishui/qishui-qr-login.js) 的扫码确认流程。QQ 项目为 MIT，其余三项为 AGPL-3.0。沿用本项目已有依赖及源码公开、许可附件流程，未复制上游登录实现、客户端身份或桌面会话。代码许可不授予平台接入资格。[MusicKit](https://developer.apple.com/documentation/musickit/systemmusicplayer) · [Spotify PKCE](https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow) · [播放状态](https://developer.spotify.com/documentation/web-api/reference/get-information-about-the-users-current-playback)

## 1.2.0 · Build 119 · 搜索精度与录音聚合

[正式 Release](https://github.com/yann359/Unora/releases/tag/ios-v1.2.0) · [未签名 IPA](https://github.com/yann359/Unora/releases/download/ios-v1.2.0/Unora-v1.2.0-Build119.ipa) · [正式构建](https://github.com/yann359/Unora/actions/runs/48949592054)

- 标签 ios-v1.2.0 指向 b220361f5e5323db5e3aedcd5e01a0d3f02483bf。Build 117 被新版流程替代，Build 118 预检通过，Build 119 发布为 Latest。已逐项核对 382 个源码文件、ZIP CRC、arm64、版本及 Bundle ID。公开重下载文件 14,377,480 字节，与 Actions 和 REA 核对结果一致。SHA-256 为 `5bd52b992684e6a1067c0e5525361a93ae1b4bb167d3e0da20647c80263bcee4`。
- 正式模拟器测试 106 项原生通过，界面 17 项通过、2 项跳过，无失败。跳过的是模拟器不可见的灵动岛点击及长按。真实三来源桥接搜索首批 713 ms，冷查询 1078 ms，缓存查询 3 ms，27 条结果。仅为本次构建的单次测量。未验证个人签名覆盖安装、订阅账号、真机长时播放和 Instruments。

基于 1.1.1 Build 115 和主线 6d3cd75。保留现有 UI、全部来源、账号、用户库和流式播放。REA 核对旧版 IPA 及包体，搜索逻辑按 SwiftUI → C ABI → Go 源码和实际回包验证。

### 设计与依据

- 参考 [Music Assistant compare.py](https://github.com/music-assistant/server/blob/dev/music_assistant/helpers/compare.py)（Apache-2.0）、[beets match.py](https://github.com/beetbox/beets/blob/master/beets/autotag/match.py)（MIT）和 [MusicBrainz 录音定义](https://musicbrainz.org/doc/Recording)。独立实现相关性、录音身份和可播放来源三步判断。未移植上游代码。唯一新增依赖 [go-pinyin v0.21.0](https://github.com/mozillazg/go-pinyin) 使用 MIT 许可，构建脚本收集许可正文。
- 按 [Apple 歌曲属性](https://developer.apple.com/documentation/applemusicapi/songs/attributes-data.dictionary) 和 [Spotify Track](https://developer.spotify.com/documentation/web-api/reference/get-track) 读取实际存在的录音码、作曲、版权、发行时间、热度和可播性。缺失字段不给分。优先明确的歌手和版本意图，综合专辑、录音元数据、演出记录、时长和创作者证据。发行年份和热度权重有限，未给推测结果标注原唱。
- native_search_quality.go 对每条候选规范化一次，按曲名、歌手分桶，逐一交叉核对组内 ISRC、录音 MBID、版本、专辑和时长，防止无标识记录连接两首不同录音。本地文件独立。Swift 仅保留内存中的候选映射，不把备选列表写入歌单。按可播性、账号配置、音质线索和查询耗时排序，搜索耗时只是网络代理指标。播放失败先用 4 秒预算复核同组备选，再进入有上限的全局回退。明确不可播的记录不解析，不保存在线音频。
- NativeClient 最多并发三个来源。首个有效批次立即展示，后续合并窗口 350 ms，公开搜索缓存 120 秒。旧请求取消传到 Go，无法中断的旧适配器仍受独立池限制。优先查本地索引，未命中时最多扫描最近 2500 条做拼音匹配。在线拼音、错字及英文别名仍需平台召回相关记录，多音字和无别名的跨语言曲目存在盲区。

### 通用排序验收（取代 Build 117 的初版排序）

- 所有语言、歌手、来源走相同的 Go 评分逻辑。移除平台顺位、收录平台数量和平台名称对相关性的影响。组分数取最强证据，多个相同副本不加分。相同分数按规范化元数据稳定排序。网络速度仅在确定分组后用于组内选择播放来源。播放映射及全局回退要求歌手一致。
- 区分作品和录音。只有同一 ISWC 或 MusicBrainz 作品 ID 才比较候选间的首发先后，不用同名推断同曲。兼顾明确原唱署名、原始录音码、专辑曲目和创作者。冲突作品、版本或录音码禁止合并。多数公开接口缺少作品及首发字段，不能据此确认所有原唱。补充多语言版本词，保留印度文字和泰语等组合字符。
- Go 测试按 8 组不同文字，每组 25 次随机改变顺序、延迟和竞争副本数，分别断言默认排序与指定歌手。覆盖作品首发、现场版、弱关联误合并、换源限制。再次通过 go test ./... 和核心 go vet。原九首固定回放 477 → 422 条，目标歌手首位 7/9，其中《晴天》《起风了》未命中，歌手与时长同时命中 6/9（《海阔天空》为 239 秒版本）。旧版首位歌手 3/9。
- 规则写完后从五种语言的小型候选池各随机抽取一首，以 TestSearchPrecisionSample 固定样本。日语《夜に駆ける》YOASOBI、法语《Papaoutai》Stromae、西语《La Tortura》Shakira、冰岛语《Starálfur》Sigur Rós 首位命中，韩语《봄날》首位 concorde，未命中参考 BTS。共 4/5，255 条候选合并到 221 条，减少 34 条。此次抽样不能外推全库准确率。首批中位 1187 ms，全部返回 4991 ms，排序 2.775 ms。1 首换源后非试听音频头通过，3 首试听，1 首未通过。没有真机完整播放率。此后仅修正同作品首发与演出证据冲突、俄语版本词及冲突元数据的换源保护，没有按这五首或九首改规则。
- 原九首另一次中间版在线复测为 442 → 401 条，目标歌手与时长 8/9。按同名同歌手、时长差最多两秒的宽松口径，合并后还有 10 条疑似重复，可能包括不同发行。联网结果与固定候选分别记录，避免把接口波动算成排序改进。

### 初版验证记录（Build 117 前，以下在线结果不代表最终版）

Windows 上 Go 全仓测试、核心包 vet、12 项 Node 和 7 项 IPA 脚本测试通过。新增不同歌手、版本冲突、弱记录传递误合并、指定歌手、同音错字、拼音、授权拒绝和阻塞取消测试。保留《玻璃》失败换源测试。

使用临时数据库、无用户凭证，向 Apple、酷狗、酷我、QQ、网易云、Spotify、5sing、汽水发起查询。没有凭证或未返回结果的来源不算成功。设置 UNORA_PRECISION_LIVE=1 后运行 go test ./internal/web -run TestSearchPrecisionLive -count=1 -v 可重采样。下表为开发阶段一次完整在线抽样，之后收紧了明确不可播和不同专辑回退条件。首批计时不含输入防抖和 UI 渲染。试听只验证短范围音频头。

|查询|第一条歌手与时长|首批 / 全部 ms|合并前 → 后|探测|
|---|---|---|---|---|
|晴天|周杰伦 269s|2977 / 6850|57 → 53|未通过|
|七里香|Jay Chou 297s，Qi-Li-Xiang|2174 / 8002|46 → 44|试听|
|稻香|周杰伦 223s|2154 / 8002|56 → 54|未通过|
|起风了|周深 323s，偏离目标中文首唱|530 / 3359|50 → 48|试听|
|海阔天空|Beyond 239s，偏离目标 324s|585 / 8633|32 → 26|试听|
|后来|刘若英 341s|2776 / 10973|37 → 34|未通过|
|Shape of You|Ed Sheeran 233s|618 / 9340|50 → 47|未通过|
|Blinding Lights|The Weeknd 200s|2639 / 8466|59 → 45|未通过|
|Someone Like You|Adele 285s|620 / 3079|47 → 43|换源后音频头通过|

- 以各曲常见发行歌手为参考，《起风了》按买辣椒也用券中文版本，《海阔天空》按 Beyond《乐与怒》。目标表演者命中 8/9（88.9%），歌手与目标版本时长联合命中 7/9（77.8%）。这是九首样本的原唱和最佳匹配代理指标，未逐轨取得权威原唱证明。434 条合并至 394 条，减少 40 条。缺标识的重复发行仍可能分列，未逐条标注剩余重复数。首批、全部返回、排序中位数分别为 2154 ms、8002 ms、2.093 ms。无真机完整播放成功率，1/9 非试听音频头通过，另 3/9 为试听。
- 旧版按来源到达顺序的真实首位歌手命中 3/9，首批中位数 1049 ms。相同 477 条候选回放得到 425 条，目标歌手命中 7/9。网络波动影响不同批次，未证明线上整体提速。附加在线查询全拼、指定歌手、同音错字、繁体、Live、Cover、DJ 命中预期，q l x 在线未命中，固定候选回放命中。
- 后续补充独立标注语料、账号与地区覆盖、首字母召回及真机弱网、AVPlayer、Instruments 验证。保留历次 Release，正式包以对应标签工作流为准。

## 播放内核与发布规则（2026-12-07）

本轮基于 Build 111 发布分支，使用 SwiftUI、Go C ABI 和 AVFoundation。2026-12-07 发布稳定版 1.1.1 · Build 115。沿用现有音源、数据库和应用标识。[GitHub Release](https://github.com/yann359/Unora/releases/tag/ios-v1.1.1)

- **导航**　旧实现把任何后台返回都视为播放入口。现在原生导航栈在热启动时保持原位，冷启动恢复上次 Tab 并打开该 Tab 的根页面。已展开的歌词或队列在热启动时保持原来的视图状态。只有明确点按迷你栏或请求 `unora://now-playing` 且已有队列时才展开。系统媒体入口继续可激活应用和发送媒体指令，iOS 的公开 MediaPlayer 不为普通激活提供来源，不能据此判断它来自桌面图标还是灵动岛。旧记录中的自动打开策略已废止。
- **在线与性能**　播放器按需读取 HTTP 音频，常规地址走 AVFoundation，必须带公开 Referer 的渐进式清晰音频走内存范围回调。流请求随播放项释放，账号凭证只参与平台解析。原生队列最多准备当前与下一首，切歌取消旧 Go 请求的等待并限制仍在执行的旧适配器调用。Tab 根视图只观察队列有无歌曲。保留背景音频、锁屏、控制中心、AirPlay 和现有歌词刷新。清理旧在线播放缓存目录中的 UUID 文件与独立的手动灵动岛修复页。
- **录音身份**　保存平台原记录。临时映射命中时重新解析当前授权地址。匹配按 ISRC、MusicBrainz Recording ID、曲名、歌手、专辑及精确时长排序。统一简繁体、字符宽度、标点和大小写。现场、翻唱、混音、重制、Demo 和语言版本冲突会拒绝。只有长曲名在歌手、专辑及时长均一致时可模糊匹配。时间相近且同平台候选并列时跳过该来源。授权流经过短范围音频检查后才交给 AVFoundation；解码与播放状态由播放器决定。
- **《玻璃》回归**　Apple 官方正片 ID 为 `6769327013`，页面把 Demo 单列。公开搜索找到 Apple 的 185 秒正片与酷狗同名同歌手的 185 秒候选。Apple 试听返回可识别音频字节。酷狗抽样返回歌词，音频探测失败。原错误来自旧实现把候选未通过音频检查的结果直接显示在 UI。应用现在使用简明提示，并在整曲替代耗尽后尝试能验证的同录音官方试听。用户设备上的原始条目、账户权限和 CDN 响应待真机复现。[Apple Music 正片](https://music.apple.com/us/song/6769327013)
- **版本与发布**　`ios/project.yml` 管理 SemVer。iOS 正式标签为 `ios-vX.Y.Z`，GitHub Actions 的单调递增 Build 编号在发布时与历史校验。稳定发布只在构建、校验和模拟器回归通过后进行。正式下载走 Releases，IPA 命名为 `Unora-v版本-Build编号.ipa`，附源码、校验和和许可。README 的 Latest 链接随稳定版自动更新。历史标签、Release 和安装包保留。完整长期规则见 [AGENTS.md](AGENTS.md)。

### 调研依据

- Music Assistant（Apache-2.0）的 `compare.py` 把映射、ISRC 和元数据置信度用于录音识别。Trackhop（AGPL-3.0）基于歌曲 ID、歌手列表、专辑、时间和 ISRC 做曲库转移匹配。beets（MIT）在可用时优先 MusicBrainz ID，之后以加权字段差异排序。Unora 复用这些思路，不增加服务器，不把本地曲库发到 MusicBrainz。MusicBrainz Recording ID 来自已有可信元数据时才参与本地匹配。[Music Assistant 比较逻辑](https://github.com/music-assistant/server/blob/dev/music_assistant/helpers/compare.py) · [Trackhop](https://github.com/xlollx/Trackhop) · [beets 匹配源码](https://github.com/beetbox/beets/blob/master/beets/autotag/match.py) · [MusicBrainz API](https://musicbrainz.org/doc/MusicBrainz_API)
- Folia 与 go-music-dl 均为 AGPL-3.0。参考它们的音源与歌词适配边界，继续使用现有固定依赖和许可清单。Spotify App Remote 控制已安装的 Spotify 客户端，Apple MusicKit 整曲需要签名权限和订阅。本轮保留官方目录、账号、原平台入口及获准试听。[Folia](https://github.com/chthollyphile/folia-major) · [go-music-dl](https://github.com/guohuiyuan/go-music-dl) · [Spotify iOS SDK](https://github.com/spotify/ios-sdk) · [Apple MusicKit](https://developer.apple.com/musickit/)
- REA 复核 Build 111 的发行包，证据 `ev_3a2b949e7ebed095b735a866599b608699a92a222551c263210335931df5dd8b`。导航因果来自源码和模拟器回归，包体静态证据不能判断真实 iPhone 动效或耗电。减少 SwiftUI 依赖范围的依据来自 Apple 的性能文档。持续保留真实歌词的原生时间基准。[SwiftUI Instruments](https://developer.apple.com/videos/play/wwdc2025/306/) · [AVAssetResourceLoadingDataRequest](https://developer.apple.com/documentation/avfoundation/avassetresourceloadingdatarequest)

### 当前服务能力及验收范围

匿名网络和独立测试数据库只验证公开目录与请求响应。播放探测中的音频字节不代表完整曲目已在 iPhone 播放。

| 来源 | 本轮搜索、元数据、歌词 | 授权、歌单、播放 |
| --- | --- | --- |
| Apple Music | 兼容目录检出《玻璃》正片并返回封面字段，抽样歌词缺失 | 已确认公开试听的音频响应。官方授权及个人歌单留待有资格设备账户。 |
| Spotify | 官方曲目可查询，应用内 Web API 测试需实际授权。保留官方 ISRC 字段。 | PKCE 与歌单入口保留。App Remote、真实账号及实际播放待验。 |
| 网易云 | 匿名《玻璃》搜索请求失败 | 保留兼容授权、歌单和流解析。该曲的账号资格与整曲待验证。 |
| QQ 音乐 | 两种查询返回 3、6 个结果，本次未确认指定录音 | 既有歌单和授权入口保留。本曲播放和账号待验证。 |
| 汽水音乐 | 匿名搜索请求失败 | 保留现有歌单与授权路径，播放只接受许可的清晰完整流。 |
| 酷狗音乐 | 检出目标录音及歌词 | 本曲音频前缀探测失败。个人账号和实际整曲待验。 |
| 酷我音乐 | 查询返回 1、2 首，未确认指定录音 | 公开歌单路径保留。当前无个人歌单适配，本曲播放待验证。 |

设备侧 30 分钟后台播放、真实弱网、锁屏与灵动岛、AirPlay、ProMotion、Time Profiler、SwiftUI Instrument、功耗和内存泄漏数据仍需可连接的 iPhone 和 Xcode Instruments。模拟器与匿名探测结果不作为这些项目的验收依据。

Windows Go 全量和 Go vet、12 项 JavaScript 测试及 7 项 IPA 校验器用例已通过。100 次双音源隔离搜索均返回对应查询的结果并保留单源失败状态。本机用时约 61 毫秒是测试数据和进程内处理的耗时。另通过《玻璃》录音身份、伪音频拒绝和阻塞旧请求取消回归。首个 1.1.0 构建为预验收 Build 112，REA 证据 `ev_53bd2c9eb5cdd5bb7ecfe3f28e024b8ebb370fe9f7e192b230ed649b1faa9c9f`。[Build 112 工作流](https://github.com/yann359/Unora/actions/runs/47758251414)

`ios-v1.1.0` 对应 Build 113，106 项原生单元测试通过。19 项 UI 用例中有 16 项通过、2 项因模拟器系统能力跳过、1 项歌单多选状态断言超时。该用例仍执行了两首选择的提交及导入后重启，发布 job 按规则跳过。保留该标签。1.1.1 回归通过确认按钮的选中数量等待提交，并逐一核对实际持久化的两首曲目 ID，覆盖实时搜索结果更新下的选择和保存行为。[Build 113 工作流](https://github.com/yann359/Unora/actions/runs/47761873132)

1.1.1 预验收 Build 114 和正式 Build 115 各通过 106 项原生单元测试和 17 项界面测试。两个流程均因模拟器未暴露系统媒体灵动岛而跳过点按和长按用例。正式构建覆盖冷热启动、前台恢复歌词页、连续快速跳过 11 次只播放目标曲目、歌词跟随播放时钟和歌单导入后重启。同日重复匿名探测《玻璃》，Apple 官方试听再次返回可识别音频字节，酷狗第二次查询返回空结果。[预验收](https://github.com/yann359/Unora/actions/runs/47811113269) · [正式构建与测试](https://github.com/yann359/Unora/actions/runs/47815527756)

正式 IPA 为 `Unora-v1.1.1-Build115.ipa`，arm64、最低 iOS 18.0，需个人签名侧载。标签 `ios-v1.1.1` 指向 `e8a27ffefe68f4e44c38ad81afbec4f3f1847dbb`，源码附件内 380 个文件逐一核对至该提交。从公开 Latest Release 无登录下载完整 IPA 共 14,116,066 字节，SHA-256 为 `9d12a73548c4785a2a71ba71e2a7b8588e3cc73410590addc70e8ff8630e18b4`，与构建包一致。REA 正式包证据 `ev_eee3a5a85f2a6846b8fd563c70eb87550d71e6f601464917df5658c8ce779082`。Build 102、107、111 的 Release、标签和 IPA 继续保留。[稳定版 IPA](https://github.com/yann359/Unora/releases/download/ios-v1.1.1/Unora-v1.1.1-Build115.ipa)

下一轮在带有合法授权的 iPhone 上核对各平台完整播放、个人歌单和《玻璃》原条目，录制 30 分钟后台播放与系统媒体控制证据。使用 Instruments 补测首帧音频、切歌延迟、滚动卡顿、内存及功耗，以同机型同网络下的 Build 111 为对照。

## 播放体验与多平台适配（2026-12-04）

从 Build 107 对应的 `main`（`883d6c5`）继续，开发分支 `codex/playback-platform-refresh`。SwiftUI、现有 Go 桥接、音源目录与 AVFoundation 继续作为正常应用入口。

- **播放界面与品牌**　全屏播放器为封面、歌词和队列保留同一舞台，底部功能固定在安全区内。封面与系统媒体界面共享降采样结果，播放器从封面像素提取颜色并按浅色、深色、高对比度和降低透明度调整背景。切换模式遵循系统减少动态效果设置。图标以 U 和音符符尾组成，已替换项目默认、深色和着色三套资源。[图标设计](docs/brand/design.md)
- **歌词**　统一读取 LRC、YRC、QRC、KRC 和媒体时基 TTML。AMLL 风格 TTML 的绝对时间、和声、内联翻译和罗马音与通用 TTML 的相对时间分别处理。同一时刻的同文重复折叠，跨时刻副歌保留，署名移入歌曲详情。活动区按播放器时钟计算。只有原录音携带的真实逐词时间驱动渐进高亮，试听使用全文。顺序时间容器、TTML ruby 和独立 Apple 翻译轨仍待支持。
- **音源**　继续使用已有适配器和三路并发搜索。将网关暂时失败限制为同一截止时间内最多重试一次。音源设置显示最近一次真实搜索结果。自动换源核对曲名、歌手、版本、时长和音频前缀，有 ISRC 时检查冲突。把试看片段与完整歌曲的回退分开。Spotify 授权故障时，其他来源可以继续返回结果。Apple 已连接时曲目搜索走当前授权的官方目录。Apple Music 与 Spotify 有可用链接时支持官方试听，并提供在原平台打开的入口。汽水和咪咕的 iOS 播放只接受适配器提供的明文完整音频。iOS 的音频导出暂不开放 Apple、Spotify、汽水和咪咕来源。
- **系统集成**　Siri 捷径让用户暂停或继续当前队列，复用锁屏和应用内的播放引擎。全新启动且无当前队列时会提示先在 Unora 选歌。锁屏、控制中心和 AirPlay 继续走系统媒体会话。运行时验收见后文。

### 音源实测矩阵

使用 Windows 上的独立测试数据库和匿名网络，以「周杰伦」查询两次，以「晴天」复测歌曲、专辑和公开歌单。结果按单项能力记录。音频前缀只验证少量可识别字节。完整播放、实际音质和个人歌单需用授权账户另测。

| 来源 | 搜索实测 | 播放与音质 | 封面与歌词 | 账号和歌单 |
| --- | --- | --- | --- | --- |
| Apple Music | 兼容目录返回 30 首。「晴天」有 20 张专辑、9 张歌单。官方目录待签名授权 | 试听路径及原平台入口。MusicKit 应用内完整播放待接入 | 抽样有封面地址。实时 TTML 待验证 | MusicKit 系统授权及歌单导入路径已有实现，待签名设备和有资格账户 |
| Spotify | 当前环境缺自有 Client ID 和授权 | 依平台提供的官方试听，可打开原平台。iOS SDK 的 App Remote 控制待接入 | 依 Web API 封面。官方歌词接口未接入 | 保留 PKCE 和歌单导入，配额与授权待测试账号 |
| 网易云音乐 | 匿名搜索出现 HTTP 502 | 合法可达流待真机核对，码率待测 | 已知公开曲目 ID 返回 61 行时间标签。本样本只有逐行时间 | 兼容扫码及歌单，待真实账号 |
| QQ 音乐 | 「周杰伦」返回空。「晴天」返回 3 首、10 张专辑、18 张歌单，部分支持 | 1 个样本返回可识别音频前缀，整曲与音质待测 | 抽样有封面地址和歌词。历史 QRC 样本有逐字 | 当前使用既有凭证和导入接口，官方第三方账号接入待确认 |
| 汽水音乐 | 两次返回空或无效 JSON。当前样本不可用 | 仅尝试明文完整流，官方保护曲目需原平台 | 兼容封面与歌词，本轮回包待测 | 既有凭证和兼容歌单入口，官方接入资格待确认 |
| 酷狗音乐 | 10 首 / 一次超时。「晴天」有 10 张专辑和 10 张歌单，歌曲为空 | 可达流和音质待测 | 兼容封面与 KRC，历史样本有逐字 | 既有来源账号能力及歌单待真机抽查 |
| 酷我音乐 | 8 首 / 一次超时。「晴天」有 4 首、10 张专辑、10 张歌单 | 抽样未确认音频前缀，音质待测 | 抽样有封面地址，另一样本返回 63 行时间标签。本样本只有逐行时间 | 兼容公开歌单，个人歌单适配不可用 |

### 调研与许可

- Apple 的 iOS 27 指南记录从迷你栏进入播放页、点击歌词跳转及独立查看署名的路径。Unora 用系统语义字号呈现曲名和歌手，在大字号和短屏开放纵向滚动。封面最大 440 点，播放按钮保留 60 × 52 点触控区域，底栏采用原生 Liquid Glass 或系统材质，并遵循透明度和对比度设置。Apple Music 本体的动画内部参数与触感强度缺少运行时样本。[iOS 播放队列](https://support.apple.com/en-ca/guide/iphone/ipha4521ef7d/27/ios/27) · [歌曲署名和歌词](https://support.apple.com/en-ca/guide/iphone/iphb9bf483aa/27/ios/27) · [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) · [图标规范](https://developer.apple.com/design/human-interface-guidelines/app-icons)
- REA 对已发行的 Build 107 做包结构与完整性复核，SHA-256 与发行记录一致。证据 `ev_50a38476b9daa1891b5a2ca5ed174a660c27fb7c247ed951154aad4c2fb4666c`。它对应 Unora 的静态发行包。Apple Music 的公开操作与设计说明来自 Apple 文档。
- 对比同源适配库的版本 `1d7694026e7f`、聚合 API `7b24f0ed4a21`、参考播放器 `157d2ddb71d2` 及 Folia `a82d000d077e`，均为 AGPL-3.0。前两项目基于同一个源库，可比较接口统一和音质表达。Folia 的来源插件和歌词时间轴提供架构参考。此轮继续使用已经列入第三方许可清单的固定 Go 依赖。[music-lib](https://github.com/guohuiyuan/music-lib) · [go-music-api](https://github.com/guohuiyuan/go-music-api) · [go-music-dl](https://github.com/guohuiyuan/go-music-dl) · [Folia](https://github.com/chthollyphile/folia-major)
- AMLL `4d8e0270e95c` 为 AGPL-3.0。TTML DB `1f62b7b06f15` 在 GitHub 标为 CC0-1.0。只参考格式规范，测试文本为自编内容，无需分发库里的歌词。 [AMLL 格式文档](https://github.com/amll-dev/applemusic-like-lyrics/blob/main/packages/docs/src/content/docs/en/guides/lyric/ttml.md) · [TTML DB](https://github.com/amll-dev/amll-ttml-db)
- Spotify iOS SDK 授权后控制 Spotify 客户端，Web API 提供目录及账户数据。MusicKit 完整播放需要应用的播放会话、授权和订阅资格，现行适配把官方目录与 AVFoundation 试听分开。[Spotify iOS SDK](https://developer.spotify.com/documentation/ios) · [ApplicationMusicPlayer](https://developer.apple.com/documentation/musickit/applicationmusicplayer) · [Siri App Shortcuts](https://developer.apple.com/documentation/appintents/getting-started-with-the-app-intents-framework)

### 当前验收

- 2026-12-05 已发布 Build 111。公开 IPA 已完整匿名下载，SHA-256 与构建附件一致。发布标签指向构建所用的源码提交。[下载 Unora.ipa](https://github.com/yann359/Unora/releases/download/build-111/Unora.ipa) · [Release 与对应源码](https://github.com/yann359/Unora/releases/tag/build-111)

- Build 111 对应 `724bbff7ca03466f1c5e57d57f4441933f08b649`。iPhoneOS arm64，最低 iOS 18，未签名供个人重签，大小 14,129,503 字节。SHA-256 为 `ad43e82a04bcab7c02ec3f173d22db5c18ab76676a3732b8fd1215604e63d3e9`。核对 377 个归档文件、Mach-O 平台及签名、启动图标、后台音频声明和 Siri 快捷指令元数据，REA 包证据 `ev_3a2b949e7ebed095b735a866599b608699a92a222551c263210335931df5dd8b`。[构建流程](https://github.com/yann359/Unora/actions/runs/47339491149) · [IPA 与对应源码](https://github.com/yann359/Unora/actions/runs/47339491149/artifacts/15843968879)
- Build 110 的 110 项原生单元测试通过。界面回归发现全屏容器的辅助功能标识覆盖了子控件标识，另有清空搜索后的状态断言超时。Build 111 移除容器标识、扩大迷你栏的展开触控区，并重跑回归。[Build 110 测试报告](https://github.com/yann359/Unora/actions/runs/47334417444/artifacts/15843765581)
- Windows 的 Go 全量回归、Go vet、12 项 JavaScript 测试及 7 项 IPA 校验器测试通过。macOS 的 Xcode 26.6 / iPhoneOS SDK 26.5 构建通过，编译图标与主稿轮廓重合度 99.82%。Build 111 在 iPhone 17 Pro Max 模拟器上通过 110 项单元与 17 项界面测试，0 失败，2 项灵动岛测试因模拟器无法访问系统目标而跳过。通过的界面用例包括深浅色播放器、搜索清空、歌词点按、暂停拖动、恢复和切歌。[测试报告](https://github.com/yann359/Unora/actions/runs/47339491149/artifacts/15847616053)
- iPhone 的个人重签、真实账号、整曲、音质、锁屏、灵动岛、Siri、AirPlay、后台耗电和不同尺寸下的触感待真机验收。Apple Music 实际歌词回包和兼容源的服务可靠性取决于平台与地区。

## 播放界面与逐字歌词（2026-12-03）

- 从 Build 102 继续。全屏播放工具栏锚定底部安全区，滚动内容为三项操作留出空间。播放控制、AirPlay 路由器和队列维持原架构。音频缓存、队列就绪等内部状态继续供诊断，播放器仅保留需要处理的播放错误。
- 网易云 YRC、QQ QRC、酷狗 KRC 由现有适配库转换为保留时间的 LRC。iOS 读取真实段落时间并兼容解码后的原始 YRC、QRC、KRC、增强 LRC 及媒体时间基准的常见 TTML。TTML 支持段落与嵌套时间片，当前不支持顺序容器与外部实体。已验证 TTML 解析样本。Apple 音乐来源的实时 TTML 回包尚未验证。
- 歌词视图直接读取 AVPlayer 当前项时间，只在歌词可见且前台播放时调度动画。拖动进度条时预览目标位置。手动滚动后可选择跟随播放，点击演唱行可跳转。元数据单独呈现。只有本曲时间段使用逐字过渡，缺少逐字时间或来自跨源匹配的歌词按逐行显示。
- 新增来源格式、歌词边界、长音、资料分隔、回退缓存和模拟器播放跳转回归。免登录样本抽查中，QQ 与酷狗返回带逐字边界的 LRC，酷我与网易云样本返回逐行时间，咪咕公开请求遇到网络超时。

### Build 107 交付与验收

- 源码 `2eca9105c55cd7fcdecd00553810a70b6129186d`。iPhoneOS arm64 未签名 IPA，最低 iOS 18。经 Actions 附件校验、IPA 结构校验、SHA-256 和 374 份对应源码逐文件比对。IPA 大小 13,984,620 字节，SHA-256 为 `d4fb765cea1382b4019201e228babdeb295bb62600af3b1a90de6c99ff904900`。[直接下载 IPA](https://github.com/yann359/Unora/releases/download/build-107/Unora.ipa) · [Release 与对应源码](https://github.com/yann359/Unora/releases/tag/build-107)
- Swift 109 项通过。iPhone 17 Pro Max 模拟器完成界面回归，涵盖浅深色底部工具栏、点击歌词定位、暂停拖动进度、恢复播放、切歌重置和逐行回退。实际截图核对了工具栏与播放控制之间的间距，以及拖动前后的歌词选中状态。系统灵动岛点按、长按仍因模拟器限制跳过。另有 Go 全量、JavaScript 12 项、IPA 校验器 7 项通过。[Actions 测试](https://github.com/yann359/Unora/actions/runs/47041527638) · [模拟器报告](https://github.com/yann359/Unora/actions/runs/47041527638/artifacts/15689998372)
- Build 105 的旧断言仍把歌词文件标题作为应删除内容，已更新为验证标题不参与演唱时间轴。Build 106 的新增界面用例遇到系统无效点击坐标，已复用测试内的可见区域点击方式。Build 107 在相同应用实现上完成重测。
- 下一步在 iPhone 上检查 ProMotion、耗电、长时间后台播放、锁屏和实际 AirPlay 路由。继续验证不同曲目的源时间轴质量、现场版与录音室版差异，以及旧版 iOS 的布局。

## 第一阶段 · 2026-12-01

**目标与范围**　建立独立品牌，重构全局原生 UI，同时保护来源、账号、歌单、播放和系统集成。继续开发时先读本文，核对当前源码、Git 提交、测试和真实设备记录。

**迁移**　原库保留，最新开发分支为 `codex/native-experience-vnext`，基线 `9a714866b9f44a83029332add6536964d36dca49`。Build 54 后的七次提交包含在新项目。旧 Build 57 的 104 个 Swift 测试中有一个因实时来源数据差异失败，未通过流程。新的缓存验证只对实际命中的各来源核对歌曲。原链接与各构建历史见本页下方。

**架构与兼容**　SwiftUI → NativeClient / C ABI → Go 音源与 SQLite。AudioEngine 使用 AVFoundation 和原有系统媒体会话。沿用应用标识、文档目录、数据库、UserDefaults、Keychain 服务与授权回调。保留 13 个在线来源及本地来源。历史项目名仍可出现在技术标识、开源署名或历史记录里。

**设计与实现**　[共鸣 U 图标与外观规范](docs/brand/design.md)。真实推荐、来源搜索、系统键盘、资料库与详情、播放栏、歌词、设置与许可披露均纳入本次改版。支持跟随系统及用户已有主题。

**公开发布审查**　Gitleaks 8.30.1 扫描源历史，定位一个硬编码公共服务示例 Token；仅在源码中移除两条未使用的示例常量，不迁移含旧值的历史对象。以原贡献和源提交建立快照提交，旧库作为可追溯备份。音乐授权和第三方许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。静态扫描不能证明第三方接口授权。

## Build 102 验收与交付（2026-12-02）

- 源码提交 `bc9aa9b5005c46f19aea1cbbf66dc7054e1e4244`，版本 1.0.0，最低 iOS 18.0。安装包为未签名 iPhoneOS arm64，包含新图标、AGPL、第三方许可证和对应源码提交。编译图标与主稿轮廓重合度 99.64%。[Release](https://github.com/yann359/Unora/releases/tag/build-102) · [直接下载 IPA](https://github.com/yann359/Unora/releases/download/build-102/Unora.ipa)
- Swift 自动化 104/104。iPhone 17 Pro Max 模拟器（iOS 26.5 / Xcode 26.6）界面测试 16 通过、2 跳过、0 失败。跳过的是系统灵动岛点按和长按。Windows Go 全量回归、12 项 JavaScript 检查、7 项 IPA 校验器测试、Apple Music 中转 Linux CI 均通过。[iOS 构建与模拟器报告](https://github.com/yann359/Unora/actions/runs/46599756049) · [中转 CI](https://github.com/yann359/Unora/actions/runs/46595076643)
- 模拟器验证涵盖真实推荐与搜索、全部在线来源入口、仅本地来源无结果、键盘、播放栏、歌词、真实搜索添加与文本导入后重启持久化、授权入口与未配置提示、深浅色及跟随系统、九种主题与搜索页辅助大字号。Build 101 暴露的音乐库点击冲突和搜索筛选刷新问题已修复。截图及各项证据随报告公开。README 展示无外部专辑封面的画面。深色播放器使用明确标注的虚构曲目。[Build 101](https://github.com/yann359/Unora/actions/runs/46595076737)
- IPA 文件 13,918,316 字节，SHA-256 `8b5c139e60a84019fc7647aa0823bdb606a63d89de511960ac3f21ce94907d05`。已从公开链接匿名下载并校验完整 SHA-256。另核对 Actions 附件哈希、ZIP 完整性、对应源码归档 368 份文件、iPhoneOS 包结构、背景音频声明及显示名。REA 包检查证据 ID 为 `ev_4771f797b3a329113547a8fb439a5d937d12ae39a0fc441a7624e32ae7c93bea`。
- 仍需 iPhone 真机验收：用原签名身份覆盖安装，以及检查旧账号、收藏、歌单和本地文件。实测 30 分钟后台与锁屏播放、控制中心、灵动岛、耳机中断、弱网恢复、主屏幕图标外观和有资格账号的真实授权。设备授权、商店上架及每个供应方的服务可用性仍有外部条件。
- 后续优先记录上述设备证据，处理实际兼容性问题。当前阶段的 SwiftUI 验收使用一款 iPhone 模拟器。iOS 18、其他尺寸和 Android 安装包留待各自设备流程验收。


---

# 原项目开发记录（迁移前）

## 音源账号升级（2026-11-22）

分支 codex/native-experience-vnext；基线 dbf11ae / Build 54，手机实际安装版本待用户核对。审计 c241446，验证逻辑 d3e04ab，账号界面 b2310c1，歌单接入 be518c5。六个平台的接入资格、身份、资料范围、播放和真机记录见 [账号连接矩阵](docs/music-account-connection-matrix.md)。

- MusicAccounts/SpotifyOAuth：系统 MusicKit 优先；请求 storefront 与个人歌单后记录连接，订阅独立。浏览器路径沿用已有明确选择；Spotify 独立恢复和验证真实昵称、头像。兼容凭证与身份验证分开。
- AccountViews/ProfileViews：六个常用平台优先；配置折叠，Spotify 缺配置可通过主入口展开；二维码过期清除，手动凭证只更新对应平台。复用原生 Form/List 和系统底部 accessory，键盘和真机遮挡待实测。
- internal/web/native_accounts.go 及测试：歌单返回空数组不足以验证身份；适配器不存在返回 unsupported。SourceViews/AppleMusicLibraryScreen：平台选择器联动原生苹果资料库、分页和导入读取器。播放器、原有来源和 SQLite 结构沿用。
- 深入核对依赖后确认 QQ 两种扫码使用预置第三方应用标识，已在原生能力表和桥接入口限制；其余搜索和有权使用的凭证/歌单功能保留。新增原生 MusicKit 授权动作、配置失败与无目录播放资格的受控测试，六平台导航测试及显式浏览器验证反馈。
- 已补原生页面回归，构建与测试结果待回填。无 Apple 签名资格、Spotify 已登记应用、QQ 合作资质或六个真实账号的验证证据。恢复点为本分支账号升级提交；先完成云端构建，再用真实签名和官方账号按矩阵验收。

### 14 来源扩展探测

以隔离库并发调用已有 Go 搜索入口，覆盖五个关键词和三类搜索，本地来源仅测歌曲和歌单。下表按每次请求的结果归类。原始记录位于工作区 `../outputs/vnext-p0-multisource.json`。

| 来源 | 有结果 | 空列表 | 返回错误 |
|---|---:|---:|---:|
| apple | 12 | 3 | 0 |
| bilibili | 10 | 0 | 5 |
| fivesing | 8 | 2 | 5 |
| jamendo | 3 | 8 | 4 |
| joox | 13 | 1 | 1 |
| kugou | 13 | 1 | 1 |
| kuwo | 12 | 2 | 1 |
| local | 0 | 10 | 0 |
| migu | 13 | 1 | 1 |
| netease | 12 | 3 | 0 |
| qianqian | 5 | 8 | 2 |
| qq | 8 | 4 | 3 |
| soda | 0 | 10 | 5 |
| spotify | 0 | 0 | 15 |

### Build 54 验证与安装

- Xcode 26.6 / iPhone 17 Pro Max 模拟器，Swift 原生测试 103/103 通过；受控测试完成连续 100 次查询、20 次换源。UI 13 通过、2 跳过、0 失败。跳过项是系统灵动岛的点按和长按，模拟器没有暴露可定位区域。深浅色播放器回归通过。[完整测试报告](https://github.com/yann359/go-music-dl/actions/runs/44848908207/artifacts/14685890634)
- 本轮源码 dc444423a11f961437545c168a56d7a28e32760d，上一进度提交 74cbe00。1.0.0 / Build 54，包名 MusicDL，Bundle ID com.guohuiyuan.musicdl.nativedesign。保留已有 iOS 18.0 部署下限；本轮重点适配 iOS 26+，iOS 27 真机未测试。
- 本机复核 Actions artifact digest、ZIP CRC、匹配源码 SHA、IPA SHA256、Info.plist、arm64 和后台 audio，校验结果与 CI 相同。IPA 共 14758741 字节，SHA256 `9711d0b20aab21ba17ba484b591fd9ba3db45336e746e3903fde6cb8eec5efc6`。Build 52 原包哈希已复核。
- 本地 `../outputs/ios-release-build/build54-vnext-p0/MusicDL-Build54-P0.ipa`，亦可从[构建附件](https://github.com/yann359/go-music-dl/actions/runs/44848908207/artifacts/14684719510)解压 IPA。将 IPA 放入 iPhone 的“文件”，在 SideStore 的 My Apps 点 + 导入，使用原有签名身份完成签名并打开。真实安装和资料保留需在设备核对。
- 恢复点：使用上述 Build 54 在 iOS 27 设备执行下表，保留时间、曲目和异常。若复现播放或搜索问题，先关联设备操作时间与诊断，然后修改对应实现。P1 及以后阶段待继续。

### P0 验收记录

本轮受测源码 `dc444423a11f961437545c168a56d7a28e32760d`，[Build 54](https://github.com/yann359/go-music-dl/actions/runs/44848908207)。Windows 扩展回归 `go test ./...` 通过。保留 Build 52 的安装包。

| 真机验收项目 | 操作和判定 | iPhone 17 Pro Max / iOS 27 |
|---|---|---|
| 30 分钟与三首歌 | 记录设备系统、三首有权播放的曲目、起止时间；退桌面并锁屏，逐首记录是否完整播放 | 未测试 |
| 系统媒体控制 | 锁屏和控制中心分别暂停、恢复、下一首、拖进度；回 App 核对曲名、封面、进度、按钮 | 未测试 |
| 灵动岛 | 记录系统是否展示；点按系统可交互区域并核对恢复页面；长按后切歌 | 未测试 |
| 中断与耳机 | 来电后恢复，来电期间主动暂停后保持暂停，AirPods 断开后保持暂停 | 未测试 |
| 弱网、断网与换源 | 首曲准备时断网再恢复，快速切歌、暂停、换源，核对旧歌不会覆盖新歌 | 未测试 |
| 搜索与来源 | 连续搜索 100 次、换源 20 次，记录关键字、来源、异常与复现步骤 | 未测试 |
| 安装及冷启动 | 用原 SideStore 身份签名导入，记录真实安装结果及多次重新打开后的资料与播放行为 | 未测试 |

本机未枚举到 USB 连接的 iPhone。真机有结果后按项目填写实际时间、系统版本和证据，再决定 P0 是否通过。

## 当前阶段：Apple Music 浏览器连接代码与Build52验证完成（2026-11-14，真实授权待配置）

## vNext · P0 进行中（2026-11-21）

- 1.0.0，分支 `codex/native-experience-vnext`。按用户确认从 Build 52 / 71877c4 继续。首个实现提交 e543ca86bf4a8b063d59b065a26e8dd555e04757；Build 53 为中间版本。
- AudioEngine、NativeAppModel、PlayerViews 共用播放切换意图；迟到的中断结束通知不再暂停已经手动恢复的歌曲。预载队列手动前进后立即同步曲目索引。AudioEngineTests 增加迟到通知和快速切换断言。
- NativeClient 过滤重复搜索来源 ID（包括本地来源），防止构造名称字典时触发 Swift 运行时错误。SearchSession 区分全部来源失败和部分来源失败；授权错误保留操作提示。SearchSessionTests 增加重复来源、授权及 100 次查询 / 20 次换源的受控测试。
- Go ABI、缓存与单一 MPNowPlayingSession 继续复用。现有设置用于诊断；当前使用的公开 API 没有桌面专属显示开关。保留从后台返回时恢复播放页的既有策略，通过图标返回也会恢复。来源审计、Swift 测试、真机结果分别记录。
- Windows Go 四包通过（含缓存），桥接 Node 6/6、IPA 校验器 7/7。14 个来源分别执行一次真实查询，详见 docs/verification/vnext-p0-sources.json；7 个在线来源返回歌曲，3 个在线来源及空本地库返回零条，Spotify 缺少授权，Apple 超时，汽水响应解析失败。外部探测使用隔离库，未使用个人凭据。
- iOS 工作流已启用当前分支推送。Build 54 模拟器及包核验通过，详细结果见下。真机未测试：前后台/锁屏 30 分钟、三首真实曲目、实际媒体岛打开、耳机/来电、弱网恢复、SideStore 安装。下一步核对最终构建与测试，并在设备执行上述验收；P0 未签收。

- 用户明确确认没有 Apple Developer Program 和 HTTPS 域名/服务器，本轮先完成代码与配置检测。没有部署或伪造Apple授权，未索取私钥/密码/Token。基线345818e/Build48；分支codex/apple-music-browser；先读源码、Git历史与本文。[研究、配置、失败记录与验收矩阵](docs/ios-apple-music-browser-2026-11-14.md)。
- Apple账号页已优先显示“通过浏览器连接 Apple Music”，保留独立“系统授权”备用；状态、重新授权、取消、验证、断开、公开HTTPS服务地址配置及只读资料页面已接入。歌单/歌曲分页、官方目录搜索和既有Apple歌单导入已编写正式请求路径，但真实账号成功读取未验证。当前无配置时真实显示“服务配置不可用”，不会跳普通Apple登录后假装音乐已连接。
- 官方MusicKit JS v3、music.authorize、Developer Token/Media ID/Media Services key/origin已研究；不是Sign in with Apple。新增单独Go服务cmd/apple-music-relay，Apple页面处理敏感登录；原生App Keychain只保存服务会话及state/PKCE，Apple MUT在服务加密内存，不进App/URL/日志。一次性code、S256、同源/CSRF、安全cookie、固定只读API、禁跳转和限流。网页music.unauthorize、原生系统权限和本机断开含义分别说明。
- 返回采用独立custom scheme及严格state/目标/参数/有效期校验；可选Universal Link需要真实AASA和Associated Domains签名，当前未配置。使用系统默认外部浏览器，不能保证一定是Safari或无需手势自动返回。待授权十分钟、code两分钟、服务会话24小时；服务重启需重新授权。断网时远端清理可能延迟至到期，真实部署前应验证。
- 数据兼容：无SQLite迁移、无旧歌单重写。AudioEngine/PlayerViews/NativeAppModel、搜索后端与来源、原iOS签名/Bundle ID/project.yml/ios-native.yml保持；NativeRoot只加返回URL处理。新增独立relay测试workflow，不部署、不改变原IPA流程。
- 新文件：ios/MusicDL/{AppleMusicBrowser,AppleMusicLibraryScreen}.swift、ios/Tests/AppleMusicBrowserTests.swift、internal/applemusicrelay的Go/网页/测试、cmd/apple-music-relay/main.go、.github/workflows/apple-music-relay.yml；调整MusicAccounts、AccountViews、ApplePlaylistImport、Info.plist、NativeRoot、UITests。完整20份应用构建改动与受测源码已核验，详见交付JSON。
- [Build52 attempt2完整成功](https://github.com/yann359/go-music-dl/actions/runs/43545576995)，源码8e9bb4b24d0ddd45c9a29180e5c2b7f6997e7676，job132305398760。设备Release/模拟器编译、Swift102/102（新增Apple协议16项）、UI13通过/2跳过/0失败；无配置真实UI19.121秒，深/浅播放器56.645/52.055秒，原歌单双选/文本/终止重启90.527秒。两项跳过是模拟器系统媒体岛无法定位，不算真机通过。
- 首次attempt1：Swift102/102、UI12通过/2跳过/1失败，深色附件暂停点击后仍为正在播放（line180）；新Apple无配置UI及歌单流程均通过。报告14095375814已下载验digest/CRC，实际查看录屏30秒帧、AX和截图。应用与测试源码完全未改，原流程同提交重跑后全部通过；失败证据保留，不能据此承诺真机无问题。Build49–51被复查补丁取代取消，均未交付。
- Linux独立服务[CI43545288229](https://github.com/yann359/go-music-dl/actions/runs/43545288229)通过Go race/vet、网页Node6/6和独立编译（服务8份源码与IPA提交相同）。Windows原Go四包、桥接Node6/6、IPA格式7/7通过；本机race因CGO/GCC不可用未运行，不能与Linux结果混淆。实际启动无配置服务明确退出，未启动监听。所有授权成功测试使用标记清楚的协议fixture，不代表Apple成功。
- IPA：../outputs/ios-release-build/build52/MusicDL-Build52.ipa，14,760,113字节，SHA256 dfc00e5e63d6b2803cf9734d865ed462e59537457170b8974fe9070a1681c561；[IPA、匹配源码与许可](https://github.com/yann359/go-music-dl/actions/runs/43545576995/artifacts/14096875586)。原Bundle ID/MusicDL、1.0.0/Build52、arm64 iPhoneOS/iOS18+、后台audio、未签名；需原SideStore身份或有效签名覆盖安装，不需先卸载，未操作手机。
- 交付校验：两份artifact digest/CRC、IPA hash/标准ZIP/结构/资源/CI与本地结果、源码ZIP CRC及20份改动文件逐字匹配8e9bb4b；实际查看最终Apple主入口/系统备用、浅深暂停/清空、歌单双选/导入/重启截图。[交付证据JSON](docs/verification/apple-music-browser-build52.json)。本次最后只补文档，不改受测App代码。
- 未完成：真实开发者资格和服务部署、Apple登录/2FA/同意权限、浏览器MUT上游请求、真实歌单/歌曲/搜索/导入、Safari返回、Universal Links、原生签名服务资格、新包iPhone后台/锁屏/控制中心/媒体岛验收。下一轮先读本文/报告/git log，按部署步骤配置服务，再逐项实际验收；不能把配置检测/协议测试当作真实Apple连接成功。

## 当前阶段：跨平台歌单导入已构建交付（2026-11-12，Build48自动化通过，真机待验）

- 基线 `cf62e57`；备份分支 `backup/pre-playlist-import-20261112`；开发分支 `codex/playlist-import`。已先读取本文件、原生/Go 源码与提交历史。原有界面、音源、搜索后端、AudioEngine、后台/锁屏/控制中心/系统媒体岛、签名与 Actions 配置保留。
- 现有架构：SwiftUI → NativeClient/C ABI → Go；SQLite Collection/SavedSong；手工歌单本地持久化，历史 imported 类型只保留外部引用。歌曲用 source+id 辨识；在线与本地共用 Song/AudioEngine 队列；extra 包含来源解析所需信息。两个新入口仅显示于自建歌单。
- 已实施：现有 SearchSession 搜索多选添加（最多200首）、同源ID去重、事务批量追加、移除关联；CSV/TXT/JSON/M3U/M3U8 文件与文本预览；分页平台读取；元数据自动匹配、版本/歌手/时长检查、手动选择；确认后写入、结果筛选、失败重试、暂停取消、后台暂停、重启恢复、未匹配元数据保留且禁止假播放。
- 网易云和QQ：已用生产Go代码真实分页读取公开歌单，分别200首/4页、100首/2页，共300条信息写入隔离SQLite并关闭重开验证。此结论仅是公开元数据导入，不代表整曲播放或iPhone验收。Spotify官方PKCE与Apple MusicKit路径已实现，缺真实账号授权/签名能力，未验证成功。酷狗、YouTube Music、SoundCloud及其他平台未开放链接导入，支持文件/文本；不将Folia桌面播放等同于iOS歌单权限。
- Folia最新源码 `a44758bbc02929225ca7304b5a4c4580d7b4e87b`：八个指定文件均实际下载/核对，路径存在；初始浅克隆等待期间先按提交读取源码；之后克隆成功，HEAD同为a44758b，八个文件逐一核对与固定提交原文一致。只参考能力注册、分页、身份与本地路径匹配思路，独立实现，未复制播放器或第三方适配实现。MusicDL/Folia均附AGPLv3文本；本次无代码移植，原署名/源码打包分发保留。[技术映射、平台证据与验收矩阵](docs/ios-playlist-import-2026-11-12.md)。
- 数据决策：不新增/删除SQLite表或列、不重写旧记录；沿用SavedSong.Extra扩展元数据和顺序，旧行维持原顺序，新批次追加原始曲序；只保存本地关联。可恢复预览独立在Application Support/PlaylistImports/<歌单ID>.json，原子写入与文件保护；每页/每10首检查点，进后台和暂停立即保存。回滚代码不会删除旧库，新元数据行仍在库中，旧版本显示与排序有限制。
- 新文件：`internal/web/playlist_import{,_provider,_test}.go`、`internal/spotify/playlist_import.go`、`ios/MusicDL/{PlaylistImportService,PlaylistImportView,ApplePlaylistImport}.swift`、`ios/Tests/PlaylistImportTests.swift`。调整NativeClient、NativeScreens、Go dispatch/collection/Spotify track模型、桥接与UI测试；完整清单以本分支git diff为准。
- 本地验证：Go四包通过、Node6/6、IPA结构测试7/7；新增Go格式、URL安全、批次事务/回滚、重复、曲序、重开持久化、元数据替换、重定向/限流和真实公开歌单导入通过。Build48已通过原有macOS Actions全流程：设备Release与模拟器编译、Swift86/86、UI12通过/2跳过/0失败。跳过是无法定位的系统媒体岛轻点/长按，不计作真机通过。
- 构建进展：Build44设备/模拟器与Swift83/83通过，因后续修复被替代取消；Build45设备/模拟器、Go/JS/ZIP、Swift86/86通过，UI10通过/2跳过/1失败。已实际查看录屏帧和AX树，iOS搜索键盘展开会隐藏导航栏的完成按钮；改为安全区域固定确认区，Build48已验证通过，失败包未交付。
- Build46确认按钮已可操作，文本导入及重启恢复实际通过；双选计数暴露首次选择插入清除行导致列表下移、第二首被底部搜索框遮挡，录屏核实只选中1首。已将清除移至固定区、增加逐首选中状态校验并重新构建，未交付失败包；Swift86项及原有UI10项保持通过。
- 最终构建：[Build48完整成功](https://github.com/yann359/go-music-dl/actions/runs/43162079340)，源码 `6ec4cf513e47e1af6bb29f628afe648889926d6b`，job `130995398031`。新歌单真实UI完成双选/批量保存/文本确认/终止重启（64.757秒）；播放器浅深色独立流程均成功（45.555/59.460秒）。本次仅调整旧UI测试可见框触控及拆分主题，AudioEngine/PlayerViews/NativeRoot/NativeAppModel与基线无差异。
- 本地交付 `../outputs/ios-release-build/build48/MusicDL-Build48.ipa`（14,654,034字节，SHA256 `e394c23c70fb14befef6c3a99f3ac0c0c3f39c31f38e632b9dab1a86b2ea9e80`）；[IPA/匹配源码/许可证artifact](https://github.com/yann359/go-music-dl/actions/runs/43162079340/artifacts/13919805249)。原Bundle ID、MusicDL、1.0.0/Build48、arm64 iPhoneOS、iOS18+、后台audio、未签名；沿用原SideStore身份或有效签名覆盖安装，无需卸载。未操作手机重签/安装，未发布新的公开Release。
- 交付校验：CI与本地IPA结构核验一致；IPA/SHA、两份GitHub artifact digest/ZIP CRC、源码ZIP CRC、17份改动文件与受测提交逐字一致。已实际查看新歌单及浅深播放器截图；[完整交付核验](docs/verification/playlist-import-build48.json)。最终文档在构建后单独提交，IPA对应应用源码始终为6ec4cf5。
- Build47 attempt1新歌单UI完整通过（77.317秒），Swift86/86通过；整体失败是原有冷启动播放器双主题UI遇到系统动画通知等待约60秒、超过原120秒预算，测试runner重启。当时未修改播放器/动画/限时，先重跑同一提交原工作流；不将失败轮次称为完整通过。
- Build47 attempt2新歌单UI再次通过（69.020秒），原生86/86通过；旧播放器深色收起后AX语义点击未展开导致队列断言失败。已核实截图/AX可见框且生产PlayerViews/NativeRoot/AudioEngine无修改；只修正测试实际触控定位，浅/深主题拆为独立120秒用例，保留并强化真实暂停/展开/清空断言。此后Build48完整通过；不交付失败轮次。
- 限制/下一步：公开接口可能变更或限流；单次5000首/5MB、分页50首（Apple100）、逐首匹配与最多3来源并发。没有声称拥有私有接口授权、绕过DRM或版权。仍需新包iPhone播放、切歌、真实后台、锁屏/控制中心及媒体岛回归；Spotify/Apple账号验收；未完成项应继续，禁止重做已交付媒体逻辑。

## 当前阶段：灵动岛安全修复与独立八色主题已交付（2026-11-11，Build43自动化通过，真机待验）

- 已按要求阅读状态、源码和Git历史；基线28abc31，分支codex/media-repair-theme-colors；构建源码 `4e6c5d47c8e85b708a710f5e14c1b1a269cbac48`。本轮不使用REA，不重做整个App，不改搜索、下载、收藏、来源、数据库或签名配置。[实现、修改文件、官方依据、失败记录与下一步](docs/ios-media-repair-themes-2026-11-11.md)。
- 设置新增“灵动岛修复”，完整设置内及我的偏好区均可进入。真实核对音频配置/调用错误/中断、实际item与当前会话媒体信息、自有六项命令注册、会话范围及更新采样；只修复确认异常，回读失败/状态变化明确报错。保留歌曲、进度和队列，不调用停止/定位/重建/音频重新激活；健康状态不重复发布。结果、限制和脱敏Diagnostics均已接入。
- 外观保留跟随系统/浅色/深色及原存储键；独立八色、圆形卡/对勾、即时生效与持久化，统一主题传播到按钮、播放进度、导航/开关和选中状态，保留Liquid Glass。恢复默认仅写两个外观键，不删歌曲/缓存/下载/账号。八色明暗16套采样文字对比度≥4.5。
- [Build43完整运行](https://github.com/yann359/go-music-dl/actions/runs/42994771737)全部成功：Go四包、JS6/6、ZIP格式7/7、设备Release及模拟器编译、原生XCTest76/76（媒体13、主题4，含真实C ABI与控制通道），UI10通过/2跳过/0失败。UI验证24种颜色/模式组合、重启恢复、恢复默认、修复播放/暂停、Home返回及展开播放器真实暂停。Xcode26.6/SDK26.5，iPhone17 Pro Max/iOS26.5模拟器，不等于用户iPhone/iOS27.3实测。
- [iPhone直接下载Build43 IPA](https://github.com/yann359/go-music-dl/releases/download/ios-build43/MusicDL-Build43.ipa)；[下载页、匹配源码及许可](https://github.com/yann359/go-music-dl/releases/tag/ios-build43)。本地 `../outputs/ios-release-build/build43/MusicDL-Build43.ipa`，14,447,292字节，SHA256 `3bd2a61d47f2c9f69c551701c67947d92d18fa3f4177af5ea06a1c80651c90ad`。原Bundle ID、MusicDL、1.0.0/Build43、arm64 iPhoneOS/iOS18+、后台audio、未签名；用原SideStore身份或自己的有效签名覆盖安装，无需先卸载。未操作手机签名或安装。
- 已核验IPA ZIP CRC/完整尾记录/标准压缩/无加密或重复路径、Payload/MusicDL.app、Info/Mach-O/可执行权限/依赖/资源；CI与本地核验一致，15份修改源码逐字匹配提交。GitHub artifact digest、源码ZIP CRC、公开下载完整字节与SHA均通过；公开下载副本再次通过同一结构核验。[交付核验JSON](docs/verification/media-repair-themes-build43.json)。
- 系统限制：按钮不能强控灵动岛时机/动画；音频激活只报告实际调用及中断证据，无法用兼容公开接口查询全局实时状态；仅核对本App持有的会话/指令，当前无已知Live Activity类型，不伪造全局活动数量或结束未知活动。两项UI跳过为系统岛轻点/长按不可定位；原生zoom返回后底部附件的模拟器AX激活点限制及真机触控仍未验收，最终流程使用真实展开播放器控件，未冒充底部点击通过。锁屏/控制中心、真实后台及手机重签/安装、系统动画均需新包真机验证。
- 失败或取消的Build36–42均未交付；具体断言、坐标舍入、底部AX命中与旧提交调度问题如实保留在报告。下一步按报告在原手机覆盖安装、播放/暂停执行修复、切主题与重启，再验证系统控制及岛交互；不以模拟器或格式校验替代LCSign/iPhone实装。

## 上阶段：真机日志驱动的媒体时序修复（2026-11-11，Build35自动化通过，新包真机待验）

- 已实际读取用户的真机media-session.jsonl：20,818字节、45条有效记录，Build28/iOS27.3；北京时间07:56:25–08:25:56。[完整分析与证据边界](docs/ios-real-device-media-timing-2026-11-11.md)。原始用户日志不入库。
- 一引擎/一会话，仅启动时自动active，无主动认领、反复激活或重建。正常播放多次前后台时metadata_updates稳定5；远程暂停确实进入App。故Build29删除主动提升不是这份日志中现象的已证实根因，不能继续归咎于重复创建/闪写。
- 确认源码时序缺陷：资源准备尚无currentItem，play已设置rate1，publish却从请求队列发布歌曲/封面并启用命令。真机两段preparing窗口与之相容。旧state是publish缓存，日志未记录原生item/status，因此不把rate1或缓存preparing当作实际发声/屏幕可见性的证明。
- 修复：唯一MPNowPlayingSession使用官方自动发布，静态信息绑定真实AVPlayerItem，系统从player维护动态时间/播放状态；真实item ready后才激活音频会话并发起原生播放，准备期间暂停不自动抢播；有限后台任务覆盖准备阶段，开始播放/暂停/中断时释放，系统到期取消并提示重试，不靠静音或空player保活。没有前后台条件隐藏、固定延时、清信息假动画或私有API，没有改动画。
- schema2诊断加入毫秒/单调时间、事件序号、item/timeControlStatus、会话标识、实际命令与inactive/中断事件；仍有界且无歌名/地址/凭证。MiniPlayer仅补无障碍播放状态，UI探测等待真实playing后截图；搜索/下载/来源/数据库和签名不动。
- 分支codex/real-device-media-timing，基线36d6a43，构建代码91983c00fd6096e4ed5ba111bb897696d62628ed；新增两项准备门闩回归，保留原有媒体/业务回归并验证自动发布。[Build35](https://github.com/yann359/go-music-dl/actions/runs/42945824242)全部成功：Go四包、Node6/6、设备Release/模拟器编译、Swift67/67（媒体会话8项），UI7通过/2跳过/0失败。Xcode26.6/SDK26.5，模拟器iPhone17 Pro Max/iOS26.5；不是用户的iOS27.3真机。Build30–33被修订取代取消；Build34诊断字典类型推断编译超时，明确类型后修复，未交付失败包。旧IPA保留，本轮不使用REA。
- [Build35 IPA与匹配源码](https://github.com/yann359/go-music-dl/actions/runs/42945824242/artifacts/13823144437)已下载至`../outputs/ios-release-build/build35/music-dl-ios-native-unsigned.ipa`，14,354,553字节，SHA256 `41de973b2ca4c08ea2eef0c45fade4d067df82cb27fa58011591d75717f0ec8d`。原Bundle ID、MusicDL、1.0.0/Build35、arm64 iPhoneOS/iOS18+、未签名、后台audio；源码匹配91983c0，IPA/hash/ZIP CRC/服务器artifact digest及CI与本地核验一致。云端IPA有效期至2026-12-11，本地副本保留。[原始测试报告](https://github.com/yann359/go-music-dl/actions/runs/42945824242/artifacts/13824235276)已下载并验digest；[交付核验JSON](docs/verification/real-device-media-build35-delivery.json)。没有操作手机安装或重签。
- 按用户要求增加iPhone直接下载：已发布[Build35验证包下载页](https://github.com/yann359/go-music-dl/releases/tag/ios-build35)及[独立IPA直链](https://github.com/yann359/go-music-dl/releases/download/ios-build35/MusicDL-Build35.ipa)，附匹配源码、许可证、第三方声明和hash，不必下载Actions ZIP。二进制与受测Build35完全相同，只更名为MusicDL-Build35.ipa；仍须SideStore签名覆盖安装，未声称Safari免签安装。[公开下载核验](docs/verification/build35-public-download.json)。
- 用户要求的“前台真实播放不显示歌曲小岛→Home自然承接”仍需新包真机验证；两项UI跳过正是轻点/长按媒体岛无法定位，不能算通过。已实际查看Build35前台和稳定Home截图，均未见媒体岛，不能证明真机显隐或丝滑过渡。这份日志不包含岛可见性、手势动画或签后entitlements，不能认定已定位全部视觉根因，也不能未经证据归因SideStore。已修复可重现的媒体时序缺陷；动画与呈现由系统执行，公开API不提供强制隐藏前台媒体岛或操纵Home媒体岛过渡的能力，同机Apple Music仍为验收对照。

## 上阶段：用户确认 Build28 提前上岛，核心体验未达成（2026-11-11）

- 用户已明确确认：手机运行 **Build28**，在 App 内点歌即显示**封面+波形的紧凑小岛**；期望是 App 内不显示歌曲小岛，滑回桌面时通过系统过渡自然承接。不是旧包或自动展开的大卡片问题。用户另确认是 **SideStore直接安装的独立App，不是容器运行**；这不等于已证实签名不匹配。用户另确认**同机Apple Music确实前台不显示、退出桌面才显示**，因此当前App表现相对该对照未达标。此为用户提供的真机反馈，未由本机远程观察。
- 因此 Build28 的65项原生回归/UI流程通过，只证明那些受测功能，没有证明核心前台→Home视觉体验成功；本项重新记为**未达成**。不能用“系统控制”直接认定当前异常符合 Apple Music 行为。
- 复查 Apple [WWDC22 5:32–5:56](https://developer.apple.com/videos/play/wwdc2022/110338/?time=332)：单个 MPNowPlayingSession 自动作为默认会话，不需要 becomeActiveIfPossible；主动提升用于同一 App 多会话的选择。现有代码在播放和资格变化时仍主动提升，属于多余干预，已移除方法、调用和重试标志，保留单一会话、信息中心和命令中心。这一事实不证明它就是提前上岛的根因。
- 继续实时发布正确元数据，不按前后台隐藏、不延迟到 background、不创建假岛；没有公开的 Home 手势进度/媒体岛动画控制接口。本轮没有将多余调用删除包装为已经实现目标动画。
- 修改：`ios/MusicDL/AudioEngine.swift`；`ios/UITests/NativeVisualTests.swift` 增加 App 内播放→Home 之前的截图，和已有 Home 图保留对照。既有媒体/暂停/切歌/后台/系统探测回归保留；搜索、下载、音源和界面设计未动。本轮不使用 REA。
- 新分支 `codex/island-system-handoff`，基线 `552c84f`。Node6/6、diff检查通过；代码 `2a711e08e1d315d6aebee2b1b6d8b3f406663c61` 的 [Build29](https://github.com/yann359/go-music-dl/actions/runs/42928367771) 全部成功：Go四包、Node6、设备/模拟器编译、Swift65/65、UI7通过/2跳过/0失败。跳过仍是系统岛不可定位，不能证明核心视觉目标已实现。
- [Build29 IPA/匹配源码](https://github.com/yann359/go-music-dl/actions/runs/42928367771/artifacts/13815463642) 已下载至 `../outputs/ios-release-build/build29/music-dl-ios-native-unsigned.ipa`，14,350,439字节，SHA256 `4c980040a56abe13ffc964a7f516c8a25aa962f2c0b8acc7f4119ce26e7a894a`。原Bundle ID、MusicDL、Build29、arm64 iPhoneOS/iOS18+、未签名、后台audio；本地与CI验证JSON一致，源码/附带hash/ZIP CRC/GitHub artifact digest已核验。旧包保留，未操作手机安装或签名。[原始测试报告](https://github.com/yann359/go-music-dl/actions/runs/42928367771/artifacts/13816521561)，日志 `../outputs/island-native-build29.log`。
- 复查Build28导出图发现 `system-media-home-probe` 为Home退场动画中间帧，不能证明桌面稳定后的岛状态；不能用截图或模拟器skip冒充丝滑过渡已验收。本轮已查看Build29的 `foreground.png` 和 `home-transition.png`，两图均没有可辨认的媒体岛内容；模拟器不能复现/验证用户的真机视觉差异，新增前台图不替代真机录屏。
- 下一步取证：现有Build28已可在“文件→我的iPhone→MusicDL→Diagnostics→media-session.jsonl”导出日志，无需为了取日志再装包；核对实际运行bundle/build、app_state、session_active与事件序列。已向用户请求该文件，当前尚未收到。回滚本轮代码：`git revert 2a711e0`。
- 真机最终验收必须分别观察：①App内开始播放不提前显示歌曲小岛；②滑回桌面时系统自然承接；③重新进App后的呈现与Apple Music同机对照；同时验证锁屏/控制中心/暂停/切歌。若仍失败，需手机实际 `Diagnostics/media-session.jsonl` 与短录屏定位运行身份/场景及系统呈现；当前没有这些证据，不能认定签名、SideStore或系统版本为根因。

## 上阶段：原生灵动岛时机与过渡复查（2026-11-11，Build28自动化通过，真机待验）

- 本轮不使用 REA；已先读源码、Git 历史及本文。从干净 `3afcf14` 建立 `codex/island-native-transitions`，保留历史 Build26。范围仅媒体系统交互，不改 UI 设计、搜索、下载、来源或签名。
- 已在线读取用户指定的四份 Apple 官方资料及媒体时间/会话文档；[本轮报告](docs/ios-native-island-transitions-2026-11-11.md) 记录来源、根因、测试与真机矩阵。没有 Apple Music/iPhone 实测，不把文档推断写成同机对比。
- 确认没有 ActivityKit/自制岛/重复生产引擎。前台显示系统 Now Playing 不能据此认定异常，公开 API 不承诺仅后台上岛；保持前后台真实信息，不延迟、不清空隐藏、不用私有 API。
- 修复 `AudioEngine.swift`：系统元数据按显著变化发布，每秒只保留本地状态刷新；seek、循环新 item、封面/时长/队列/实际速率仍即时同步；先对齐当前 item 的曲目索引与封面，避免异步 KVO 使新进度配旧标题。停止/销毁重置发布缓存，前后台不重建会话。诊断新增累计 metadata_updates。
- 修复 `NativeAppModel.swift`：后台返回确需恢复 FullPlayer 时禁用额外 zoom/sheet 动画，避免与系统返回动画叠加；已显示时不重复恢复。用户主动展开动画保留，不自动播放/seek。
- `MediaSessionTests.swift` 新增连续进度/前台不重发、暂停 seek、即时切歌身份、同曲新 item 时间锚点回归；保留全部旧测试。本地 Go 四包、Node 6/6、diff 检查通过。`NativeVisualTests.swift` 收紧歌曲目标识别并补充长按/系统暂停恢复探测，无法定位明确 skip。代码 `d55096eafc577cc0ce0d8a2521b70e4a04935098` 的 [Build28](https://github.com/yann359/go-music-dl/actions/runs/42923690865) **全部成功**：macOS Go四包/Node6、设备与模拟器编译、Swift65/65（64单元/受控回归+1真实C ABI集成），UI7通过/2跳过/0失败。两项跳过均为模拟器没有暴露可识别媒体岛，不能当作轻点/长按通过。Build27被补齐探测的新版本取代取消，未交付。
- [Build28 IPA/匹配源码/许可证](https://github.com/yann359/go-music-dl/actions/runs/42923690865/artifacts/13813703204) 已下载至 `../outputs/ios-release-build/build28/music-dl-ios-native-unsigned.ipa`，14,353,065字节；SHA256 `e9aa3d5570f67db085b4c5f04bbfca3bb7635438f7e30f68bbd9aeb11f0a6ef7`。MusicDL、原Bundle ID、1.0.0/Build28、arm64 iPhoneOS、iOS18+、未签名/未加密、后台audio。源码、资源/依赖、hash、ZIP CRC、GitHub artifact digest及本地/CI验证一致；旧包保留，未重签/安装。云端有效至2026-12-11（本地时间）。[测试报告](https://github.com/yann359/go-music-dl/actions/runs/42923690865/artifacts/13814302395)，原始日志在外层 `outputs/island-native-build28.log`。
- 尚待真机：前台播放→Home→返回、锁屏/控制中心控制、轻点/长按岛、切歌/暂停及 Apple Music 同机对照。系统决定岛显隐、暂停保留时长、形态和系统动画；不能承诺强制前台隐藏或已彻底修复签后激活。
- 回滚代码：`git revert d55096e 1b349ba`；状态记录单独docs提交，不改变已通过验证的Swift源码。

## 上阶段：原生媒体岛交互专项（2026-11-10，Build26自动化通过，真机待验）

- 代码 `755451b00f741f68ad6d9b0261fd6ecb6e82aaee`，[Build26](https://github.com/yann359/go-music-dl/actions/runs/42811102169) **成功**：Go四包、Node6/6、iPhone设备/模拟器编译、Swift XCTest62/62（61单元/受控回归+1真实Go C ABI集成）；UI7通过/1跳过/0失败。实际媒体岛探测因模拟器未暴露可定位目标跳过，不能据此宣布iPhone轻点/长按已修复。
- 三源真实C ABI搜索返回30首，首批945ms、全部8021ms、热请求2896ms、2来源命中缓存；这是本次网络样本，不表示三个来源都成功，也不作为iPhone延迟指标。2项非preview原生启动/搜索UI与5项fixture UI通过，未重复前轮205组来源矩阵。
- [下载Build26 IPA/匹配源码/许可证](https://github.com/yann359/go-music-dl/actions/runs/42811102169/artifacts/13762827822)，云端有效至2026-12-10。本地 `../outputs/ios-release-build/build26/music-dl-ios-native-unsigned.ipa`，14,350,298字节；SHA256 `6095d2aa8aa5dfd069becb8cc1f0a85bba45ea9168472811f3742bb7a4ab92a6`。实际包：MusicDL、原Bundle ID、1.0.0/Build26、arm64 iPhoneOS、iOS18+、未签名/未加密、后台audio；ZIP/资源/依赖/Mach-O、附带hash/源码、GitHub artifact digest及本地/CI校验完全一致。旧IPA保留；完整 [交付JSON](docs/verification/island-build26-delivery.json)。
- 真机验收仍待：SideStore覆盖重签、桌面轻点/长按、锁屏/控制中心、后台整曲。安装后“文件→我的iPhone→MusicDL→Diagnostics→media-session.jsonl”核对实际build/bundle/scene-active；没有真机激活日志，不将C宣告彻底修复。已修复可证实的页面恢复缺口并改进官方会话绑定；A/B保持系统呈现。
- 历史Build25 `42809023352`：62项原生测试61通过/1失败；无Build24的KVO异常/进程重启。唯一失败是暂停元数据用`as? Float`读到nil；明确发布Float(0)，并按NSNumber读取数值，继续断言暂停为0、原生速率0、stop清理及命令禁用。原始日志及53,699,146字节完整报告保留在外层outputs，报告digest/ZIP CRC已核验；UI/IPA跳过，没有交付该失败包。修订在Build26通过。

- 基线 `4e9e094`，独立分支 `codex/now-playing-island`；用户设备iPhone17/iOS27.3。只核查媒体会话、场景恢复与重签身份，未重复全项目审计。
- 已读取实际Build23 IPA：build=23、MusicDL、原Bundle ID、后台audio与单场景；当前手机安装版本无法远程读取，不能声称一致。
- REA 6.4.0真实调用并审查Build23归档，证据 `ev_87e450f88ec37fb80066d1b4d332248bbd5eacaa6130dbd0de9db5ce2eaf9fb3`。Windows原生运行时不可用，不假称观察Apple Music或iPhone。官方资料/10问题/证据边界见 [研究报告](APPLE_MUSIC_DYNAMIC_ISLAND_RESEARCH.md)。
- A/B与系统呈现策略相容，保持原样；C分“未激活App”和“已激活但未恢复播放器”。已确认旧scene active只重连服务，没有恢复当前页；无真机日志，不宣称该导航缺口就是完全无法返回的唯一原因。
- 代码：单一MPNowPlayingSession绑定AVQueuePlayer，使用同session信息/命令中心；播放器重建解绑旧会话；后台真实返回恢复FullPlayer但不自动播放/seek/重建；加入有界Files诊断日志，可核对手机实际build/bundle及系统激活时间。
- 保留iOS18+与现有构建链，未混用iOS27 NowPlaying框架，未添加Live Activity、假岛、私有API或自我openURL。Swift新增媒体/场景测试与系统可定位媒体岛探测；探测无法定位时明确skip，不用app.activate冒充岛点击。
- Windows Go四包与Node6/6通过，业务Go源码/搜索/音源未改；macOS实测结果见上，不用旧Build23冒充本轮修复包。
- 首次代码检查点 `1d5f2b52a3328768d33bedb93ca7b87f28937e9c`，[Build24](https://github.com/yann359/go-music-dl/actions/runs/42806577036) 设备编译通过、测试失败，原因如下。研究报告已补isActive不是全局归属证明的边界。
- Build24真实失败：退出/重建会话时出现 `Cannot remove an observer MPNowPlayingSession ... currentItem ... not registered` / NSRangeException，旧播放器用例也受影响，未上传IPA。日志 `outputs/island-build24.log`。已撤销“整会话销毁前逐个removePlayer”的重复观察者清理，改由会话生命周期释放其KVO；仍禁用旧命令并清理元数据。保留原用例与新会话回归，不捕获/吞掉NSException。另将活动会话请求限制在显式播放/资格变化，避免ticker反复请求；准备修订后重验。
- 用户已补充同机Apple Music对照：iPhone17/iOS27.3轻点直接返回Apple Music，而MusicDL不能。C是相对原生参考的异常，不是“27.3全体音乐App正常语义”；这是用户提供的真机结果，非REA远程观察。具体失败层和手机安装Build仍待诊断；锁屏/控制中心结果未收到。

## 上阶段：REA 审计、故障修复与 Build23 IPA 已交付（真机待验）

- 分支 `codex/rea-search-crash-audit`；最终构建源码 `c1f965733aaf973ff6ffb1797e454cdb12a1c98b`。修复提交 `5c34f8f`、`351eabd`、CI准备修复 `c1f9657`；保留全部历史、13在线来源+本地、当前UI/播放器/数据库与旧IPA。
- 根因：旧自动换源搜索/验证worker的panic跨协程逃逸（修复前真实子进程退出码2、修复后通过）；播放解析ABI缺保护；本地空成功掩盖在线失败；旧music-lib导致Apple新版页面解析失败。已修复并加入回归、脱敏异常栈及Release搜索阶段日志。
- REA 6.4.0真实调用的JS/IPA/上游静态证据已存档；Windows不支持其iOS运行时，Ghidra未配置。Swift/Go根因由源码及受控执行交叉验证，不冒充REA反编译或真机结果。
- Windows Go六包 **364通过 / 15条件跳过 / 0失败**；Node **6/6**，vet和后端构建通过。上游39组真实搜索、当前205组后端检查+3组全源聚合另行完成；12在线平台返回歌曲，Spotify仍受官方OAuth配置限制。真实换源3候选，酷我/咪咕片段通过，JOOX失败。
- [最终Build23](https://github.com/yann359/go-music-dl/actions/runs/42792576244) **全部成功**：Swift XCTest **59/59**（58项单元/受控回归+1项真实C ABI集成），UI **7/7**（2项真实原生启动/搜索+5项界面fixture回归）。真实键盘搜索、点击进入播放器、Home返回与清空用例通过，未将fixture或模拟器当作iPhone实测。
- [下载新IPA及对应源码/许可证](https://github.com/yann359/go-music-dl/actions/runs/42792576244/artifacts/13754860083)。本地 `../outputs/ios-release-build/build23/music-dl-ios-native-unsigned.ipa`，**14,337,073字节**；SHA256 `7e8efc21c734c6083ea305f9407372d9fd358e2dc2a69f09fe85b10a89b8a169`。arm64、iPhoneOS、iOS18+、版本1.0.0/Build23、未签名/未加密；纯英文名称MusicDL，Bundle ID仍为 `com.guohuiyuan.musicdl.nativedesign`，后台audio保留。ZIP、Mach-O、资源、动态依赖、源码、CI/本地校验及GitHub artifact digest一致。云端有效期至2026-12-10，本地副本保留。
- Build21被新运行取消；Build22因模拟器测试进程bootstrap耗尽步骤10分钟而失败，未上传IPA。真实日志后将冷启动/bootstatus拆为独立准备步骤，Build23全部重验通过；未删除测试或放宽断言。日志/失败诊断及最终报告在外层 `outputs/rea-*`。
- 尚未进行iPhone重签/安装/整曲/真实断网/锁屏中断验证，未获取用户ips或Jetsam。Spotify匿名Web Player/TOTP路径未接入现有OAuth边界；咪咕部分专辑、5sing歌单及JOOX探测限制如实保留。下载ZIP后解压IPA交给SideStore重签，沿用原身份及Bundle ID覆盖安装，不主动卸载旧App。
- 逐文件根因、REA证据、全部来源差异、12场景证据类型和真机日志步骤见 [本轮完整报告](docs/ios-rea-search-crash-audit-2026-11-10.md)；[交付核验JSON](docs/verification/rea-build23-delivery.json)。

## 本轮过程记录：REA 搜索/换源回归审计

- 干净起点 `8eac5d4`，独立分支 `codex/rea-search-crash-audit`；上游已重新 fetch，仍为 `c445ddd`。本轮停止功能/UI扩展，所有13在线来源和本地、现有UI/播放器/数据库均保留。
- REA 6.4.0 已真实调用：当前JS静态分析、Build20 IPA归档核查、上游app.js静态分析；完整证据在外层 `outputs/rea-regression-audit-2026-11-10.json` 和 `rea-upstream-evidence-2026-11-10.json`。Windows不能执行REA iOS运行时，Ghidra未配置；不宣称REA审过Swift/Go执行栈或完成真机验证。
- 新增受控真实panic子进程复现：旧自动换源搜索及验证worker均退出码2（`outputs/rea-panic-before.log`）。已复用按来源有界请求池保护两路径，保留健康来源；补齐播放解析ABI保护，Release也记录脱敏符号栈。
- 修正本地空结果掩盖在线错误：无结果且有错误一律显示失败明细；Swift保留网络错误类型，区分解析/服务/来源异常；增加Release搜索阶段日志。
- Windows Go六包 **364通过 / 15条件跳过 / 0失败**；Node **6/6**，go vet、后端构建通过。真实矩阵及聚合已另行执行成功，来源详情即将写入本轮报告。
- 追加确认：当前依赖旧于上游，Apple旧bundle匹配失败；精确更新 `music-lib` 到上游 `af5e6d8` 后复验Go仍364/15/0，Apple五词120首/0歌曲错误。上游独立工作树39组真实搜索通过；本轮最终205组矩阵+3组聚合通过（125首歌/104专辑/119歌单），并非所有平台都成功。
- Spotify上游新匿名Web Player/TOTP搜索路径未引入现有官方OAuth边界；入口保留，未配置时明确失败。已用nativebridge依赖清单核查没有链接music-lib/spotify匿名实现。
- 真换源3候选：酷我/咪咕音频片段成功，JOOX失败；不等于真机整曲播放。逐来源差异、REA证据、修复路径及验收表见 [本轮报告](docs/ios-rea-search-crash-audit-2026-11-10.md)。
- 首轮macOS [Build21](https://github.com/yann359/go-music-dl/actions/runs/42788448454)（`5c34f8f`）已通过Go/JS、设备Release和模拟器Go库构建，XCTest在执行；它不含最后依赖对齐，不作为最终交付。本轮最终macOS/XCTest/UI/IPA待后续工作流完成，下节Build20仅为历史包。尚无iPhone crash/ips报告或真机验证。
- 最终代码候选为 `351eabdc65391d93bef12bba417cd64d635f6cd9`；[Build22](https://github.com/yann359/go-music-dl/actions/runs/42789761149) 已通过Go/JS、设备Release及模拟器Go库，XCTest进行中。Build21被同分支新运行按工作流并发规则取消，不是已通过的交付包；最终IPA下载和本地核验仍待完成。
- Build22终态：XCTest步骤10分钟超时，UI/IPA上传跳过，**没有交付IPA**。实际 `scheduling.log` 显示09:27:41拿到worker、09:37:18才完成bootstrap，而步骤09:37:03已超时；不能计为已执行测试通过或断言失败。日志 `outputs/rea-build22.log`、测试诊断ZIP保留；已把模拟器冷启动/bootstatus拆为独立15分钟步骤并保存服务日志，测试断言与原10分钟测试预算不变，准备新运行。

## 上阶段：搜索恢复与IPA交付完成（2026-11-10）

- 分支 `codex/search-parity`，干净起点 `4ce3d96`；原修复`52acc6e`及此前功能保留。最终构建代码为`65dbda79373ab13c6b947e4dabf8684cd148cfee`，上游比对`c445dddb66eec1b34c04fb16a72577f1115285c7`。
- 搜索：键盘立即提交、450ms防抖、代次/取消隔离；全部注册来源+本地，按三种能力筛选并保存偏好；3来源并发、部分先显示、独立错误；120秒有限内存缓存；查询归一、稳定相关性排序、保留版本/音质的精确去重；本地跨字段组合查询。
- 根因修复：HTTP诊断包装吞掉EOF导致完整响应后io.ReadAll无限循环及全源超时；已保留EOF并改有界异步日志，真实UI显式开启追踪回归通过。正常启动只保留基础计时，深层追踪显式开启且不记录敏感错误URL。
- 换源：严格歌名/歌手/时长/版本候选、用户选择、完整Extra音频Range验证，失败不改队列；原平台Spotify未配置/失效不阻止其他来源元数据匹配，实际Spotify候选仍需授权。保留原播放器引擎、播放页、底部导航、账号与数据库结构。
- Windows Go六包 **360通过 / 15条件跳过 / 0失败**；Node **6/6**、go vet、后端构建通过；增量lint **0 issues**。真实API审计另行显式执行。
- 真实后端：五关键词205组检查，另3组全来源聚合105首歌/84张专辑/121张歌单；11个在线源有歌曲，Apple旧适配器与Spotify配置受限；5sing歌单及咪咕部分专辑抽查失败。真实晴天换源3候选，酷我/咪咕音频通过，JOOX未通过。
- 最终 **Build20 `42756768725` 全部成功：Swift 56/56、UI 7/7**。真实Go启动、开启追踪的聚合键盘搜索、点击播放、后台返回及清空均通过；C ABI三源34首，首批562ms、全部1058ms、热缓存低于1ms。网络样本波动，不宣称稳定提速百分比。
- 已核验未签名arm64 iPhoneOS IPA（iOS18+，后台audio、Bundle ID不变）：外层 `outputs/ios-release-build/build20/music-dl-ios-native-unsigned.ipa`，14,325,073字节，SHA256 `65d4fe0afb8fb025439dbce9f042eb73c9b26bfc6c8c40c4f084f3279247adee`；源码/产物digest/资源/Mach-O/CI与本地核验一致。
- [GitHub IPA下载](https://github.com/yann359/go-music-dl/actions/runs/42756768725/artifacts/13736807222)；可用SideStore/AltStore个人重签，尚未操作iPhone安装。无需部署Windows Go/Node服务；既有汽水会员解密等限制不由搜索结果掩盖。
- 真机剩余：签名覆盖安装、中文输入法、本地曲库、整曲播放及换源、真实断网、后台/锁屏/中断、Liquid Glass显示及账号地区权限；上游通用Search没有page，当前仅分批展示已返回结果；底层已发I/O仍无真正context取消。
- 逐文件清单、原仓库能力/差距、失败记录与最终验收见 [完整中文报告](docs/ios-search-parity-2026-11-10.md)；脱敏逐请求及包核验证据在 `docs/verification/search-api-2026-11-10.json`，原始日志在外层 `outputs/search-*`。

## 2026-11-09：iOS Release IPA 正式打包完成（Build 14，真机侧载待用户执行）
- 成功运行：[42633849708](https://github.com/yann359/go-music-dl/actions/runs/42633849708)，**Build 14**，实际源码 `2f0b7d43d0c80f0d1ac27d3c2faf80b1946436d8`；分支 `codex/ios-ipa-release`。基线 `52acc6e` 及原修复分支保留，未回退来源/播放器/缓存，未更改 UI、SQLite 结构或用户配置。
- 真实工具链：GitHub Actions `macos-26` / **Xcode 26.6 (17F113)** / **iPhoneOS SDK 26.5** / Go 1.26.1，Release iPhoneOS **arm64** 编译通过；不是模拟器包或演示壳。
- 当前 IPA：`../outputs/ios-release-build/build14/music-dl-ios-native-unsigned.ipa`，14,257,557 字节。**未签名、未加密、无旧签名目录及 embedded.mobileprovision**，适合交由 SideStore / AltStore Classic 个人重签；未实际在用户手机签名安装。
- IPA SHA256：`836d7f43ef0de2d7b801b18b8e8775f1785fb9656b48762cd60196ed0b65994c`。本地 IPA 校验与 CI 一致，GitHub artifact ZIP digest 一致，对应源码 SHA 一致。
- [云端 IPA / 对应源码 / 许可与核验 JSON](https://github.com/yann359/go-music-dl/actions/runs/42633849708/artifacts/13684521858)，云端有效期至 2026-12-09；本地副本不受此期限限制。解压后导入其中的 `.ipa`，不要将 artifact ZIP 改后缀。
- Bundle ID `com.guohuiyuan.musicdl.nativedesign`，显示名/可执行文件 `MusicDL`，版本 1.0.0，最低 **iOS 18.0**；后台 audio、系统音乐权限说明、Spotify callback、完整资源与所有 13 来源保留。
- 核验实际包内 Mach-O、iPhoneOS 平台、arm64、未加密/无签名、系统动态依赖、Assets.car、LICENSE、NOTICE.md、ThirdPartyNotices.txt 均通过，无缺失第三方框架；Go 静态编入 App。
- macOS 回归：Go 四包与 Node **6/6** 通过；iPhone 17 Pro Max / **iOS 26.5 模拟器**的原生单元测试 **48/48**、UI **6/6** 全部通过。真实 C ABI / SQLite / 13 来源集成，以及**不启用样例数据的真实原生启动 UI**测试通过；深浅色/歌词/空播放器/暂停返回/账号入口回归通过。合成 WAV / 通知注入不等于真实歌曲与实际系统中断。
- 首轮 Build 13：Release 与 48 单元测试通过，歌词 UI 用例因把可跳转 Button 当作 StaticText 查询而失败；根据截图和层级仅修正测试定位，未改歌词/UI实现。最终 Build 14 已全部重验通过，不交付失败构建。
- 核心启动、搜索、本地数据及 AVQueuePlayer 不需要 Windows / Node 服务。汽水会员整曲的旧桌面 bdms.node 签名路径、部分外部 FFmpeg 导出仍受 iOS 环境限制；未部署服务器、未新增付费接口。
- 仍需真机：原账号 SideStore/AltStore 覆盖重签、实际歌曲/权限、iOS 27 后台/锁屏/网络切换/蓝牙/中断与用户旧数据确认。Apple Music 真实服务仍需实际签名的 MusicKit 配置；Spotify 保持待配置；已知 Apple 兼容目录和 5sing 个别歌单限制未伪装为通过。无需向 Codex 提供 Apple 密码或签名私钥。
- 详细过程、首次失败修复、安装方法和验证边界见 [正式打包记录](docs/ios-ipa-release-2026-11-09.md)。实际核验 JSON 与日志在 `../outputs/ios-release-build/build14/local-verification.json`、`../outputs/ios-release-build/build14.log`；原有 Build 12 等安装包均保留。

## 上阶段：全部来源恢复与稳定性专项（截至 52acc6e 的历史记录，最新打包结果见上节）
- 分支 `codex/source-recovery-stability`，干净基线 `3bf0333`；原授权分支与旧 IPA 保留。未推送、未发布、未清除用户数据；SQLite 结构不变。
- 全部原有 **13 个在线来源 + 本地音乐**恢复，按 `ee4746a` 差异合并 Provider/播放/下载/歌词/CLI/账号入口。保留 MusicKit、Spotify PKCE/Keychain、Liquid Glass、歌词优化及原播放器。
- P0 播放：显式激活成功后清除残留中断；校验失败实例/丢失缓存文件；有限 watchdog 重建并保留队列/进度；状态由 AVPlayer 真值派生；旧队列清理不能删除新队列音频；过期 URL 最多重取一次。
- P0 服务：iPhone 内嵌 Go 核心，不依赖 Windows。原生收藏/本地/下载操作改走进程内路由，保留写入守卫；可选 AI 连接只绑定 127.0.0.1。修复桥接及配置数据库 sync.Once 首次失败后无法重试的问题；前端启动合并/3 次退避/前台重检，AI 重连有界。
- P1 数据：同来源 2 个底层调用槽、8 秒调用方截止、重复请求合并、跨来源搜索最多 3 并发且逐项显示；详情缓存 15 分钟复用/24 小时失效/最多 40 条及 8 MB，失败/部分结果不提升为完整缓存。详情 UUID 隔离旧请求，空/部分/成功/失败分开呈现，分页成功后才前进。缓存与存储结构独立。
- Windows 回归：Go 六包 **353 通过 / 13 跳过 / 0 失败**；Node **6/6**、JS 语法、go vet、后端构建通过；增量 golangci-lint **0 issues**。新增失败启动重试、端口被占用仍可读写 SQLite、来源隔离、详情部分/空/超时及请求合并验证。
- 真实公开接口：七个恢复来源均返回歌曲搜索结果；网易云/QQ/酷狗/酷我/咪咕/汽水/JOOX/Bilibili 抽样歌单可读；5sing 的抽样歌单详情失败，Apple 旧目录 index.js 解析失败，Spotify 缺授权配置，均不宣称可用。未验证整曲播放/所有歌单/地区与账号权限。
- 真实热歌榜两轮交叉顺序：旧路径 526.0901 / 456.6591 ms，新路径 478.7836 / 481.3941 ms，均 200 首；没有稳定网络耗时改善证据，不宣称 iPhone 性能提升比例。缓存首屏与后台恢复必须用新包实测。
- REA 6.4.0 当前可连，但无打开目标、留存证据为 0；本轮未借用第三方播放器代码。恢复来源沿用现有 AGPLv3 music-lib，保留 LICENSE/NOTICE。
- Windows 没有 Xcode、Swift/iOS SDK 或连接的 iPhone；当前 Swift 单元/UI 测试仅为源码待验收，没有新 IPA。不能把旧 Build 12 当作本轮修复包。
- 逐文件清单、原始证据、真实限制与真机步骤见 [专项报告](docs/ios-source-recovery-stability.md)。下一步：在现有 macOS 工作流构建并执行 XCTest/UI，再签名安装完成真机矩阵。

更新：2026-11-09（北京时间）。每次开发结束或可控中断前更新本文件；以下状态只描述已验证事实。

## 上阶段：六来源清理与官方账号授权（历史记录，六来源限制已被本轮撤销）
- 独立分支 `codex/six-sources-official-auth`，原始基线 `69e94bb`。原有 10 个已修改文件与 8 个未跟踪文件完整备份到外层 `outputs/six-sources-auth-baseline/`，并保存为本地检查点 `ee4746adfe82de631b2bded57da4c20c000e1013`。本轮改动另存本地提交，不推送、不强推、不重置用户数据。
- 唯一在线来源：网易云、Apple Music、QQ、汽水、酷狗、Spotify；本地文件作为独立能力保留。删除咪咕、酷我、5sing、Jamendo、JOOX、千千、Bilibili 的工厂、专属播放/下载/歌词分支、登录入口及独占测试；Go 编译依赖图已验证不含这七个适配器。公共 music-lib 保留给五个目标适配器使用。
- 根因与架构决策：旧来源由多个工厂、CLI 和 Web/原生目录共同注册，必须同步清理；旧 Apple/Spotify 只有手填凭证、没有原生授权生命周期。新增官方授权所有者，保留原播放器，原生模式隔离旧 Apple Cookie 和 Spotify Secret/Token 回退；绝不以保存凭证或获得系统权限代替实际服务验证。
- Apple 使用 `MusicAuthorization.request()`、真实用户 storefront 校验及订阅资格检查；Spotify 实现 PKCE/S256/state/ASWebAuthenticationSession/Keychain/到期刷新/401 有限重试，Go 仅接收内存短期 Access Token。统一账号页显示实际状态、能力与限制，Apple/Spotify 无默认 Cookie 输入框。
- 用户确认 Spotify Free 且不升级 Premium：真实 Spotify 授权保持“待配置”，未配置不会打开浏览器或阻塞其他来源。没有真实 Client ID、已登记回调或端到端登录结果。
- 网易云/QQ（含微信）/酷狗沿用已有兼容扫码，汽水保留已有凭证；都需实际验证账号歌单接口才显示已连接。未查证此应用具备官方音乐 OAuth 接入资格，不把原项目兼容接口标为官方授权。
- 数据兼容：旧来源条目、收藏、歌单、历史及凭证行保留，不改数据库结构；旧曲目标记来源已移除，播放队列跳过但不改保存条目。导入歌单保留已存快照。AudioEngine、PlayerViews、Lyrics.swift 相对检查点未修改，保留上轮空附件、连接、歌词重试与去重修复。
- Windows 验证：Go 六包 **344 通过 / 8 跳过**；最后请求头整理后再次通过 core 定向回归。Node 桥接 **6/6**、JavaScript 语法、go vet、Windows 后端构建、Info.plist 和依赖清理检查通过；增量 golangci-lint **0 issues**，新增 Go 文件无全量 lint 报告项。
- 未通过/未执行：全量 lint **77 项**（errcheck 49、staticcheck 24、unused 3、ineffassign 1）；`go mod tidy` 下载既有 Gio 字体测试依赖时 TLS 握手超时，go.mod/go.sum 未变。38 项 Swift 单元测试和 5 项 UI 测试在源码中就绪，Windows 无 Xcode，均未编译运行；8 项 Go 跳过用例需要账号、公开网络或显式诊断开关。
- 实际配置阻碍：Apple 需要与实际签名 Bundle ID 一致的 MusicKit App Service 和可用开发者配置，个人签名不能假定支持；Spotify 按用户决定继续待配置，当前开发模式 App 所有者 Premium 规则及回调限制见报告。没有新 IPA；旧 Build 12 不包含本轮代码。
- 修改文件、官方依据、回滚与测试边界见 [六来源授权报告](docs/ios-six-source-auth.md)；原始测试、逐文件清单及汇总证据在外层 `outputs/six-sources-verification.json`、`six-sources-go-tests.jsonl`、`six-sources-dependencies.txt`。
- 下一步仅为本轮验收：在 macOS 运行现有 XcodeGen/Release/XCTest/UI 工作流，通过后用实际签名验证 Apple Music 和 iPhone 的六来源搜索、播放、歌词、收藏、队列、后台/锁屏及深浅色安全区。Spotify 保持待配置，待用户以后主动决定满足条件时再做真实登录验证；不能宣称验收 A–I 全部通过。

## 上阶段：四项问题修复（代码已实现，iOS 验收待执行）
- 日期：2026-11-09；恢复基线 `69e94bb`，仓库初始干净，保留外层未跟踪目录、用户数据、所有旧 IPA。继续使用 `codex/ios-native-redesign`，本轮未提交/推送。
- 已定位并修改：空内容仍挂载底部附件；推荐聚合等待慢源且再串行请求榜单；歌词一次失败直接上抛；逐字方括号时间被当成整句的重复起点。
- 首页按当前歌曲启停 iOS 26.1+ 附件；来源最多 3 并行、6 秒调用截止、同源请求合并、逐项显示、成功结果 15 分钟复用/24 小时过期、单项及网络恢复重试。
- 歌词增加咪咕可取消请求、完整响应体校验和解码、最多 3 次退避重试、同曲缓存、严格歌名/歌手/专辑/已知时长匹配的已有来源降级；只对连续署名去重，保留正常重复正文。
- 修改集中在原生 Root/Client/Discover/Player、独立 Foundation 歌词解析和 Go 原生来源/歌词请求层；未改 AudioEngine、SQLite 数据结构、音源列表或视觉设计规范。完整逐文件清单、根因与恢复位置见 [四项维护报告](docs/ios-maintenance-2026-11-09.md)。
- Windows 回归：Go 六包 338 通过/11 跳过，Node 6/6，go vet、Windows 后端构建通过；增量 golangci-lint 0 issues。全量 lint 84 个存量问题未通过，不扩大范围清理；Go race 因无 CGO 编译器未执行。
- 实测 Windows 公开来源一次旧顺序/新并行：首内容 335.561/81.125 ms，全部 428.102/155.880 ms，结果数量一致；先旧后新有 DNS/连接复用偏差，不能宣称 iPhone 冷启动提升比例。受控弱源首内容 220.180/25.510 ms，仅为模型测试。
- 新 Swift 单元回归 10 项和 UI 回归 2 项已补，尚未编译运行。当前 Windows 无 Xcode/iPhone；冷/热启动、移动弱网、布局/深浅色截图、后台返回及真实歌词高亮仍待 macOS/真机验收，不能视为 A–E 全部通过。
- 依赖风险：旧 music-lib 无 context，调用方 6 秒返回后底层可能继续到两分钟；并发槽保持占用、重复请求合并，避免无限堆积。歌词备用匹配刻意保守；缺少确切歌曲 ID，未验证用户那一首上游原文。
- 下一步仅为本轮验收：运行现有 macOS 原生编译/XCTest/UI 工作流，成功后打包新 IPA 并完成上述 iPhone 检查。本轮没有新 IPA；下面历史 Build 12 不包含这些修复。

## 上阶段完成：SideStore App ID 名称修复
- 用户报告 `SideSign.DeveloperPortalError 10`，参数 `appIdName` 为 `澄音 MusicDL`；旧 Build 11 的实际包元数据含该显示名。
- 仅将 Info.plist 的 `CFBundleDisplayName`、`CFBundleName` 与应用构建 `PRODUCT_NAME` 统一为纯英文 `MusicDL`；Bundle Identifier 继续为 `com.guohuiyuan.musicdl.nativedesign`。
- 打包脚本检查构建产物及 IPA 内的实际名称、Bundle ID，防止仅改源配置却未生效。
- 不修改业务代码、播放行为或 App 内界面文案；旧 IPA 保留，Build 11 的 SHA256 再次核对未变。
- 名称修复提交：`35bfc86ae5673754d9f1e138c32c759bb3f5bbc4`；[构建 42588799339](https://github.com/yann359/go-music-dl/actions/runs/42588799339) **成功**。原有回归：17 项原生测试、2 项 UI 测试通过；未为文档结果更新重复构建。
- 新 IPA：**Build 12**，本机 `../outputs/ios-sidestore-name-fix/music-dl-ios-native-unsigned.ipa`；[云端安装包/对应源码/许可证](https://github.com/yann359/go-music-dl/actions/runs/42588799339/artifacts/13661057643)。下载 artifact ZIP，解压后将新 IPA 导入 SideStore 重签。
- 实际 IPA 内核验：`CFBundleDisplayName=MusicDL`、`CFBundleName=MusicDL`、`CFBundleExecutable=MusicDL`、`CFBundleIdentifier=com.guohuiyuan.musicdl.nativedesign`、`CFBundleVersion=12`。无 `InfoPlist.strings` 名称覆盖，arm64，后台 `audio` 声明保留，无 `_CodeSignature` 目录。
- IPA SHA256：`b71ce9fdbb548100d049b5df432bbb96bc4e94c9318048fb6b826222da60f098`；与构建附带校验文件一致，源码提交核对一致。下载 artifact ZIP 自身 SHA256 也与 Actions digest 一致。详细本地结果：`../outputs/ios-sidestore-name-fix/verification.json`。
- 本阶段源码变更仅 `ios/MusicDL/Info.plist`、`ios/project.yml`、`ios/scripts/package.sh` 与本进度文件。已完成打包和元数据修复；未在实际 SideStore/Apple 账号执行签名，错误是否消除须用户安装 Build 12 确认，不虚报安装成功。保存后停止。

## 目标与核心需求
- 将 Go Music DL 改为高品质原生 iOS 音乐客户端“澄音 / MusicDL”，面向 iPhone 17 Pro Max / iOS 27。
- 原生 SwiftUI TabView、NavigationStack、Sheet 与 iOS 26+ Liquid Glass；主要界面不使用 WebView。
- 当前恢复全部 13 个原有在线来源，另保留本地文件、WebDAV、AI API、设置；能力和可用性以专项报告的实际测试与限制为准。最新全来源指令替代历史六来源限制。
- 原生后台音频、锁屏/控制中心/耳机控制；真机测试与模拟器测试分开报告，禁止虚报。

## 当前架构
- Go 音乐核心与 SQLite 保持原有结构；新 `MusicDLRequest` C ABI 提供原生 JSON 功能接口。
- 前台管理功能可复用固定 loopback JSON 路由；音频解析经 C ABI，音频由原生文件缓存与 AVQueuePlayer 播放，不依赖网页 JavaScript 或本机 HTTP 音频流。
- Swift `NativeClient` 负责结构化数据与错误；`AudioEngine` 是唯一播放状态所有者；`AppModel` 连接原生 UI 与 AI SSE 控制。
- 原生设计使用独立品牌、系统字体、深浅色与安全区域。REA Windows 仅用于可用的静态包检查；没有观察 iPhone Apple Music 内部源码/动态界面。

## 分支与已保留版本
- 当前开发分支：`codex/ios-ipa-release`；来源修复分支 `codex/source-recovery-stability` 保留在 `52acc6e`；原授权分支 `codex/six-sources-official-auth` 保留；原 `codex/ios-native-redesign` 保持原提交，前阶段版本基于 `9b18983`。
- 上阶段通过的 Build 5：源提交 `a7c784c8ffd378418bdde33f65da746e71b58ee2`。
- IPA：`../outputs/ios-build5/music-dl-ios-native-unsigned.ipa`。
- SHA256：`72f1dc69ef597258df90f3a526961c01b6c6e7a1d64ea8046ef6069a8f8781c7`。
- 上阶段工作流：https://github.com/yann359/go-music-dl/actions/runs/42483202980 。

## 已完成与代理成果
- 上阶段原生缓存播放、音频会话、系统远程控制、中断/路由处理与后台声明。
- REA doctor/capabilities 已运行，结果摘要 `docs/rea-ios-readiness.json`；原 Build 5 IPA 已通过 REA 静态包检查。
- `docs/ios-native-design.md`：公开参考、证据边界、字体间距/交互/动效/状态规范。
- `docs/ios-native-feature-matrix.md`：历史迁移清单；当前全部来源范围以 `docs/ios-source-recovery-stability.md` 为准。
- 后端代理：`internal/web/native_client*.go`、`ios/bridge/main.go`、`Bridge.h`。
- 客户端代理：`NativeClient.swift`、`NativeClientTests.swift`，包含显式 UI 测试样例模式。
- 主代理：`DesignSystem.swift`、`NativeAppModel.swift`、`NativeRoot.swift`、`NativeScreens.swift`，以及 AudioEngine 可观察状态/队列操作。

## 上次中断点（历史恢复记录，最终结果见下节）
- 已补齐全屏/迷你播放器、LRC 跟随与点击跳转、队列排序/移除/清空、系统输出选择器。
- 已补齐我的、Cookie/二维码、完整设置/WebDAV、音源浏览/分类/榜单和用户平台歌单。
- 原管理界面 WebView 已从 iOS UI 目标中移除；不改动原网页/Android 页面。
- CI 已改为 macos-26，并校验 SDK >=26；加入原生页面深浅色截图和无 WebView 断言。
- 第二轮云端运行 `42537993412`：Go 检查、原生 release 编译、模拟器单元测试通过；UI 自动化及测试报告上传失败，最终日志归档未结束，具体原因待查。不能记为 UI 验收通过。
- 补充专辑/原始链接/VIP元数据保留、失败与空结果区分、当前换源保留队列/进度、本地及锁屏封面；等待最终 macOS 重验。
- 已将 UI 检查设备限制为 iOS 26+，优先 iPhone 17 Pro Max；使用模拟器 ad-hoc 签名；播放器断言改为可见的收起按钮，避免依赖 SwiftUI 容器的可访问性类型。
- 已取得第二轮日志：Xcode 26.6；13 项原生单元测试通过；两项 UI 测试均找不到迷你播放器的可访问性标识；报告上传为 ArtifactService/CreateArtifact 请求超时（不是已证实的存储配额问题）。将展开区域改为有明确标签的原生 Button，并移除外层重复标识，等待重验。

## 后台音频阶段测试与已知限制（保留记录）
- 该阶段成功运行：[42540853672](https://github.com/yann359/go-music-dl/actions/runs/42540853672)，代码 `97b36c9c39562dfb9376b2497e98d09763ab3744`。最新名称修复构建见上节。
- 环境：macOS / Xcode 26.6，iPhone 17 Pro Max / iOS 26.5 模拟器；不是用户的 iOS 27 真机。
- 原生测试 **17/17 通过**：AudioEngine 6、歌词解析 3、NativeClient 7、真实 Go 桥接集成 1（含 SQLite 收藏增删、原生 SSE 与音量往返）。
- Go 回归与 Node 桥接 **6/6** 通过。Windows 上 `go test ./internal/web ./internal/appshell ./core ./internal/spotify ./internal/cli ./cmd/music-dl` 同样通过。
- 收窄任务前已启动的同一次构建另有原生深浅色 UI 自动化 **2/2 通过**；此后未开展新 UI 工作，也未做人工截图验收。
- 历史失败：`42537618882` 的 SQLite 异步写/关闭竞争已修复并通过后续 macOS 回归；`42539762359` 的换源进度变零已修复，同一进度断言在最新运行通过；旧 UI 标识与上传超时也已在最新运行通过。
- 模拟器音频测试使用短合成 WAV：三段推进不等于三首真实歌曲完整播放；中断/路由用例是通知注入，不等于真实来电/AirPods。
- Windows 无 Xcode/SwiftUI 编译器；iOS 编译、模拟器与截图必须在 macOS Actions 执行。
- 无 iPhone 连接；桌面/锁屏 30 分钟、三首完整真实歌曲、系统锁屏/控制中心实际按钮、真实来电及 AirPods 测试均未执行。不能据自动测试宣称全部真机中断已修复。
- 音源可达性、账号权限、格式解码、首曲缓存延迟仍需实测；不绕过版权或付费授权。

## 后台音频阶段修改与留存安装包
- 代码阶段提交：`97b36c9`，修改 `ios/MusicDL/AudioEngine.swift`、`NativeAppModel.swift`、`ios/Tests/AudioEngineTests.swift`、`NativeBridgeIntegrationTests.swift`，修复就绪/跳转竞争和状态上报顺序；既有 UI 页面未修改。
- 详细改动、证据边界及真机步骤：`docs/ios-background-audio-stage.md`。
- 新 IPA：`../outputs/ios-audio-stage/music-dl-ios-native-unsigned.ipa`，Build **11**，arm64，包内声明后台 audio、无 `_CodeSignature` 目录，适合 SideStore 重签。
- IPA SHA256：`c2fbcaf6f09d34484dc6f889635e5cb975e816a9ce768c4faddbeda6fefd9303`；已核对构建附带校验值、对应源码提交和 Bundle ID。
- [云端安装包/源码/许可](https://github.com/yann359/go-music-dl/actions/runs/42540853672/artifacts/13641678130)，有效期至 2026-12-09。解压 artifact ZIP 后导入其中的 IPA。
- 已再次核对旧 Build 5 SHA256 未变化；未覆盖旧 IPA。

## 上一后台音频阶段与停止条件（保留记录）
- 本轮仅主智能体，聚焦后台音频与相关回归；不再开始 UI 或其他功能阶段，不重复全仓扫描/架构分析。
- 恢复时工作树干净；已有修改均保存在独立分支。保留前两阶段代码、既有 UI 与旧 IPA。
- 当前代码提交 `97b36c9`：修复原生换源/恢复的就绪与进度竞争，以及播放状态上报顺序；不改 UI 页面。
- 已确认现有后台实现：`AudioEngine.swift` 使用 `.playback` / `.longFormAudio`，`Info.plist` 声明 `UIBackgroundModes(audio)`，AVQueuePlayer 读缓存文件，MPRemoteCommandCenter 绑定系统控制。没有退后台即暂停的 SwiftUI 生命周期处理。
- macOS 验证和包核验已完成，结果如上；使用收窄指令前已启动的构建，没有为文档更新重新构建。
- 本阶段结果与恢复点保存后停止；不自动开始 UI、附加功能迁移或下一轮构建。后续先按记录执行真机验收，由实际结果决定是否需要修复。
- 必须保留的外部验收：iPhone 桌面/锁屏 30 分钟、三首完整真实歌曲、控制中心/锁屏按钮、AirPods、真实来电。Windows/macOS 模拟器测试不能替代这些结果。
