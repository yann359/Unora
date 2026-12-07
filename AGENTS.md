# Unora 开发与发布规则

- 开工前读取 `PROJECT_STATUS.md`、最新源码、Git 历史、GitHub Releases 和对应测试。确认当前公开 Release 的源码标签及构建号后继续，保留用户当前的工作。
- 每次交付更新 `PROJECT_STATUS.md` 和 `CHANGELOG.md`，记录需求、架构决策、改动、实际验证结果、风险和下一阶段计划。把模拟器、公开接口抽样及真机授权结果分别注明。
- 保留应用标识 `com.guohuiyuan.musicdl.nativedesign`、最低兼容版本、数据库、Keychain、账号回调、歌单、收藏和用户文件。账号和音频授权按各平台官方权限处理。提交与发布附件不携带账号、令牌或 Cookie。
- 正式版本遵循 SemVer。修复与性能改进升补丁位，兼容的新功能升次版本，不兼容改动升主版本。以 `ios/project.yml` 的 `MARKETING_VERSION` 为版本来源。iOS 标签采用 `ios-vX.Y.Z`，与桌面和 CLI 的标签独立。应用版本、标签、Release 标题和 IPA 名称的版本号一致。
- 正式 Build 编号始终大于已发布编号。原生 GitHub Actions 使用同一工作流的递增运行编号。发布前检查历史 Release，保留全部历史标签、安装包、校验和及关联源码。
- 测试通过后推送待发布源码并创建对应 Git Tag，由 GitHub Actions 重新构建 arm64 iOS IPA、校验包体与 SHA-256，确认包内版本、Build、源码提交及 Bundle ID。构建或测试失败时暂停稳定发布。
- 发布正式 GitHub Release 并标记 Latest。上传 `Unora-v版本-Build编号.ipa`、校验和、对应源码、提交标识与第三方许可。发布说明包含版本、Build、日期、功能、修复、性能、已知问题、兼容性和校验值。README 指向最新正式 Release，验证 IPA 可公开下载且哈希一致。
- 只追加发布历史。历史 Release、标签与安装包保持可追溯。正式下载走 Releases。
