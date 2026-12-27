import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

struct ProfileScreen: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    private var connectedCount: Int {
        client.sources.filter { accounts.summary($0.id).connection == .connected }.count
    }
    var body: some View {
        List {
            Section("音乐与账号") {
                NavigationLink {
                    if client.mode == .enhanced { EnhancedAccountsScreen() }
                    else { AccountsScreen() }
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("音源账号").font(.headline)
                            Text(connectedCount == 0 ? "连接音乐平台，读取你的歌单" : "已连接 \(connectedCount) 个平台")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }.padding(.vertical, 6)
                    } icon: {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                    }
                }.accessibilityLabel("音源账号")
                NavigationLink { UserPlaylistsScreen() } label: { Label("平台歌单", systemImage: "rectangle.stack.badge.person.crop") }
                NavigationLink { SourceBrowserScreen() } label: { Label("全部音乐来源", systemImage: "globe.asia.australia") }
            }
            Section("偏好设置") {
                ServicePicker()
                NavigationLink { Form { LyricSettings() }.navigationTitle("歌词显示") } label: { Label("歌词显示", systemImage: "text.quote") }
                NavigationLink { AppearanceScreen() } label: { Label("外观", systemImage: "circle.lefthalf.filled") }.accessibilityIdentifier("appearance-settings")
                NavigationLink { SettingsScreen(group: "playback", title: "播放与搜索") } label: { Label("播放与搜索", systemImage: "slider.horizontal.3") }
                NavigationLink { SettingsScreen(group: "download", title: "下载与音质") } label: { Label("下载与音质", systemImage: "waveform.badge.magnifyingglass") }
                NavigationLink { SettingsScreen(group: "webdav", title: "WebDAV") } label: { Label("WebDAV", systemImage: "externaldrive.connected.to.line.below") }
                NavigationLink { SettingsScreen(group: "all", title: "完整设置") } label: { Label("完整设置", systemImage: "gearshape") }
            }
            Section("开发工具") {
                NavigationLink { AIInfoScreen() } label: { Label("AI API", systemImage: "chevron.left.forwardslash.chevron.right") }
            }
        }.musicListSurface().navigationTitle("我的")
    }
}

struct AccountsScreen: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    var body: some View {
        List {
            let priority = ["apple", "qq", "spotify", "netease", "soda", "kuwo"]
            if client.mode == .enhanced {
                Section {
                    Label(client.networkAvailable ? "网络已连接" : "当前离线", systemImage: client.networkAvailable ? "wifi" : "wifi.slash")
                    Text("授权、个人歌单、收藏和单曲播放分别验证。点击平台管理本机账号。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("我的音乐账号") {
                ForEach(priority.compactMap { id in client.sources.first { $0.id == id } }) { source in accountRow(source) }
            }
            Section("更多音乐平台") {
                ForEach(client.sources.filter { !priority.contains($0.id) }) { source in accountRow(source) }
            }
        }.musicListSurface().navigationTitle("音源账号").task { try? await client.loadCookies() }
    }
    private func accountRow(_ source: NativeSource) -> some View {
        NavigationLink { AccountDetailScreen(source: source) } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 10))
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(source.name)
                    if let name = accounts.summary(source.id).account {
                        Text(name).font(.caption).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if client.mode == .enhanced {
                    Text(source.id == "spotify" && !accounts.spotifyConfigured ? "待配置" : accounts.summary(source.id).connection.status(for: source))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    AccountStatusLabel(summary: accounts.summary(source.id), pendingConfiguration: source.id == "spotify" && !accounts.spotifyConfigured)
                }
            }
        }.accessibilityIdentifier("account-source-" + source.id)
    }
}

struct CookieScreen: View {
    let source: NativeSource
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @State private var value = ""
    @State private var clearing = false
    @State private var saving = false
    var body: some View {
        Form {
            if client.qrSources.contains(source.id) { Section { NavigationLink { QRLoginScreen(source: source.id, name: source.name) } label: { Label("兼容扫码登录（原项目）", systemImage: "qrcode") } } }
            Section("兼容凭证") {
                SecureField("输入你有权使用的已有凭证", text: $value).textInputAutocapitalization(.never).autocorrectionDisabled()
                Text("仅沿用原项目的已有凭证方式，不是官方 OAuth。凭证不会明文显示；不要输入平台密码。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button(saving ? "正在保存…" : "保存凭证") { save(value) }.disabled(saving || value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("清除这个音源的凭证", role: .destructive) { clearing = true }
            }
        }.navigationTitle(source.name).navigationBarTitleDisplayMode(.inline)
            .task { try? await client.loadCookies() }
            .confirmationDialog("清除\(source.name)凭证？", isPresented: $clearing, titleVisibility: .visible) { Button("清除", role: .destructive) { save("") } }
    }
    private func save(_ text: String) {
        saving = true
        Task {
            defer { saving = false }
            do { try await client.saveCookies([source.id: text]); value = ""
                if !text.isEmpty { await model.accounts.validateLegacy(source: source.id, client: client) }
                model.notify(text.isEmpty ? "已断开" : model.accounts.summary(source.id).detail) }
            catch { model.notify(error.localizedDescription) }
        }
    }
}

struct QRLoginAttempt {
    let source: String
    let key: String
    let expires: Date
    let epoch: Int
    func accepts(source: String, key: String, active: String?, epoch: Int, now: Date, cancelled: Bool) -> Bool {
        !cancelled && now < expires && epoch == self.epoch && self.source == source && !key.isEmpty && self.key == key && active == key
    }
}

struct QRLoginScreen: View {
    let source: String
    let name: String
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var foreground = false
    @State private var showBrowser = false
    @State private var session: NativeQRSession?
    @State private var message = "正在创建登录二维码…"
    @State private var retry = 0
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            if let session, let image = Self.qrImage(session.url) {
                Image(uiImage: image).interpolation(.none).resizable().frame(width: 240, height: 240).padding(20).background(.white, in: RoundedRectangle(cornerRadius: 24))
                Text("使用\(name)官方客户端扫码").font(.headline)
                if let url = URL(string: session.url), url.scheme == "https" {
                    Button("在这台 iPhone 上打开") {
                        UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { opened in
                            if !opened && self.session?.key == session.key { showBrowser = true; message = "平台未接管此链接。可用另一台设备扫码，或在官方 App 支持时从相册识别截图。请勿分享二维码。" }
                        }
                    }.buttonStyle(.borderedProminent)
                    if showBrowser { Link("通过平台网页继续", destination: url).font(.subheadline) }
                }
                Text("确认后回到 Unora，自动检查授权。请勿向他人发送登录码。").font(.caption).foregroundStyle(.secondary)
            } else { Image(systemName: "qrcode").font(.system(size: 80, weight: .ultraLight)).foregroundStyle(.secondary) }
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 30)
            Button("重新获取二维码") { session = nil; showBrowser = false; message = "正在创建登录二维码…"; retry += 1 }.buttonStyle(.bordered)
            Spacer()
        }.frame(maxWidth: .infinity).navigationTitle("扫码登录").navigationBarTitleDisplayMode(.inline)
            .onChange(of: phase, initial: true) { _, state in foreground = state == .active }
            .task(id: retry) {
                do {
                    let epoch = client.modeEpoch
                    let created = try await client.createQR(source: source)
                    try Task.checkCancellation()
                    guard created.source == source, !created.key.isEmpty else { throw MusicAccountError.invalidToken }
                    session = created
                    message = "等待确认"
                    let expiry = Date(timeIntervalSince1970: Double(created.expiresAt ?? 0))
                    let attempt = QRLoginAttempt(source: source, key: created.key, expires: expiry, epoch: epoch)
                    var failures = 0
                    while Date() < expiry {
                        try await Task.sleep(nanoseconds: 2_000_000_000)
                        guard foreground, Date() < expiry else { continue }
                        let result: NativeQRResult
                        do { result = try await client.checkQR(source: source, key: created.key) }
                        catch {
                            try Task.checkCancellation()
                            failures += 1
                            if failures >= 3 { throw error }
                            message = "网络暂时不可用，正在重试…"
                            continue
                        }
                        failures = 0
                        try Task.checkCancellation()
                        guard attempt.accepts(source: result.source, key: result.key, active: session?.key, epoch: client.modeEpoch, now: Date(), cancelled: Task.isCancelled) else { break }
                        if result.status == "success" {
                            guard let value = result.cookie, !value.isEmpty else { throw MusicAccountError.invalidToken }
                            session = nil
                            message = "正在安全保存并验证账号…"
                            try await client.saveCookies([source: value])
                            try Task.checkCancellation()
                            guard epoch == client.modeEpoch else { return }
                            if let plugin = client.platformPlugins.first(where: { $0.id == source }) {
                                await plugin.refresh(client, model.accounts)
                                model.notify(plugin.summary(client, model.accounts).detail)
                            } else {
                                await model.accounts.validateLegacy(source: source, client: client)
                                try Task.checkCancellation()
                                model.notify(model.accounts.summary(source).detail)
                            }
                            dismiss()
                            return
                        }
                        if result.status == "scanned" { message = "已扫码，请在官方客户端确认" }
                        if result.status == "waiting", result.message != nil {
                            message = "平台繁忙，稍后自动检查"
                            try await Task.sleep(nanoseconds: 6_000_000_000)
                        }
                        if !["scanned", "waiting"].contains(result.status) {
                            session = nil
                            message = result.message ?? "授权未完成或登录码已过期，请重试。"
                            return
                        }
                    }
                    session = nil
                    message = "二维码已过期，请重新获取"
                } catch is CancellationError { }
                catch {
                    guard !Task.isCancelled else { return }
                    session = nil
                    message = (error as? MusicAccountError)?.localizedDescription ?? "暂时无法完成扫码，请检查网络或稍后重试。"
                }
            }
    }
    private static func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator(); filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)), let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

struct SettingsScreen: View {
    let group: String
    let title: String
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @State private var draft: [String: JSONValue] = [:]
    @State private var saving = false
    @State private var problem: String?
    private var keys: [String] {
        draft.keys.filter { key in
            switch group {
            case "webdav": return key.lowercased().hasPrefix("webdav")
            case "download": return key.lowercased().contains("download") || key == "embedDownload" || key == "autoCacheOnPlay"
            case "playback": return ["autoSwitchInvalidSources", "filterVersionKeywords", "versionFilterKeywords", "filterShortTracks", "normalizeChineseVariants", "lyricFontFamily", "lyricFontSize"].contains(key)
            default: return true
            }
        }.sorted()
    }
    var body: some View {
        Form {
            if group == "all" {
                Section("音乐服务") { ServicePicker() }
                Section("系统与外观") {
                    NavigationLink { AppearanceScreen() } label: { Label("外观", systemImage: "circle.lefthalf.filled") }
                }
            }
            if group == "download" { Section { Text("下载保留来源返回的音频字节。无损可用性取决于音源授权与设备解码能力，不能把普通音质自动变为无损。").font(.caption).foregroundStyle(.secondary) } }
            if let problem { Section { Text(problem).foregroundStyle(.red); Button("重试") { Task { await load() } } } }
            Section {
                ForEach(keys, id: \.self) { key in setting(key) }
            } footer: { Text(group == "all" ? "这里保留原项目所有配置。网页与命令行专用的选项仍可保存，但不会强行改变原生控件的系统行为。" : "修改后点击保存。未修改的设置与凭证会保留。") }
            if draft.isEmpty && problem == nil { ProgressView("正在读取设置…") }
            if group == "all" { OpenSourceDisclosure() }
        }.musicListSurface().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(saving ? "保存中…" : "保存") { save() }.disabled(saving || draft.isEmpty) } }
            .task { await load() }
    }
    @ViewBuilder private func setting(_ key: String) -> some View {
        let binding = Binding<JSONValue>(get: { draft[key] ?? .null }, set: { draft[key] = $0 })
        switch draft[key] ?? .null {
        case .bool: Toggle(Self.label(key), isOn: Binding(get: { binding.wrappedValue.boolValue }, set: { binding.wrappedValue = .bool($0) }))
        case .number:
            HStack { Text(Self.label(key)); Spacer(); TextField("数值", text: Binding(get: { binding.wrappedValue.stringValue }, set: { if let value = Double($0) { binding.wrappedValue = .number(value) } })).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing).frame(maxWidth: 110) }
        default:
            VStack(alignment: .leading, spacing: 8) {
                Text(Self.label(key)).font(.subheadline)
                if key.lowercased().contains("password") || key.lowercased().contains("token") {
                    SecureField("未填写", text: Binding(get: { binding.wrappedValue.stringValue }, set: { binding.wrappedValue = .string($0) }))
                } else {
                    TextField("未填写", text: Binding(get: { binding.wrappedValue.stringValue }, set: { binding.wrappedValue = .string($0) }), axis: .vertical).lineLimit(1...4)
                }
            }.textInputAutocapitalization(.never).autocorrectionDisabled()
        }
    }
    private func load() async { do { try await client.loadSettings(); draft = client.settings; problem = nil } catch { problem = error.localizedDescription } }
    private func save() { saving = true; Task { defer { saving = false }; do { try await client.saveSettings(draft); model.notify("设置已保存") } catch { model.notify(error.localizedDescription) } } }
    static func label(_ key: String) -> String {
        ["embedDownload":"写入歌曲标签与封面", "downloadToLocal":"下载到本机", "downloadLyricsToLocal":"同时下载歌词", "downloadDir":"下载目录", "downloadFilenameTemplate":"文件命名规则", "downloadTipDuration":"下载提示时长", "downloadConcurrency":"同时下载任务数", "webdavEnabled":"启用 WebDAV", "webdavUrl":"服务器地址", "webdavUsername":"用户名", "webdavPassword":"密码", "webdavDir":"远程目录", "autoSwitchInvalidSources":"播放失败自动换源", "autoCacheOnPlay":"播放时自动缓存", "filterVersionKeywords":"过滤指定版本", "versionFilterKeywords":"版本过滤关键词", "filterShortTracks":"过滤过短曲目", "normalizeChineseVariants":"兼容简繁体搜索", "lyricFontFamily":"歌词字体", "lyricFontSize":"歌词字号", "autoCheckUpdate":"自动检查更新", "disableFloatingLyrics":"关闭网页浮动歌词", "webPageSize":"网页每页数量", "cliPageSize":"命令行每页数量", "updateRepoUrl":"更新仓库", "githubProxyEnabled":"启用 GitHub 代理", "githubProxyUrl":"GitHub 代理地址", "sodaSignerUrl":"汽水签名服务地址", "sodaSignerToken":"汽水签名令牌", "sodaClientDir":"汽水客户端目录", "vgChangeCover":"视频工具：更换封面", "vgChangeAudio":"视频工具：更换音频", "vgChangeLyric":"视频工具：更换歌词", "vgExportVideo":"视频工具：导出视频", "shortcutPlayPause":"网页快捷键：播放暂停", "shortcutPrevious":"网页快捷键：上一首", "shortcutNext":"网页快捷键：下一首", "shortcutSeekBack":"网页快捷键：快退", "shortcutSeekForward":"网页快捷键：快进"][key] ?? key
    }
}

struct AIInfoScreen: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @State private var information = "正在读取接口说明…"
    var body: some View {
        List {
            Section("原生播放器连接") {
                Text("AI 指令通过原生连接交给同一个音频引擎。界面关闭或被系统挂起后，控制可达性仍受 iOS 生命周期约束。")
                Text("本机接口：127.0.0.1:37777/music/api/ai").font(.caption.monospaced()).textSelection(.enabled)
            }
            Section("能力说明") { Text(information).font(.caption.monospaced()).textSelection(.enabled) }
        }.navigationTitle("AI API").task {
            do { let value = try await client.aiIndex(); let data = try JSONEncoder().encode(value); information = String(decoding: data, as: UTF8.self) }
            catch { information = error.localizedDescription }
        }
    }
}

private struct OpenSourceDisclosure: View {
    private var sourceURL: URL {
        let repository = URL(string: "https://github.com/yann359/Unora")!
        guard let revision = Bundle.main.object(forInfoDictionaryKey: "UnoraSourceRevision") as? String,
              revision.count == 40, revision.allSatisfy({ $0.isHexDigit }) else { return repository }
        return repository.appendingPathComponent("tree").appendingPathComponent(revision)
    }
    var body: some View {
        Section {
            DisclosureGroup {
                Link("Unora 对应源码", destination: sourceURL)
                Link("原项目 · guohuiyuan/go-music-dl", destination: URL(string: "https://github.com/guohuiyuan/go-music-dl")!)
                NavigationLink("GNU AGPL v3") { LicenseText(name: "LICENSE", ext: nil) }
                NavigationLink("第三方许可证") { LicenseText(name: "ThirdPartyNotices", ext: "txt") }
            } label: {
                Label("开源信息", systemImage: "curlybraces")
            }.accessibilityIdentifier("open-source-disclosure")
        } footer: {
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
               let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                Text("Unora \(version) · Build \(build)")
            }
        }
    }
}

struct LicenseText: View {
    let name: String
    let ext: String?
    var body: some View {
        ScrollView { Text(Bundle.main.url(forResource: name, withExtension: ext).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "许可文件尚未随本次构建打包，请查看对应源码仓库。")
            .font(.caption.monospaced()).textSelection(.enabled).padding(20) }.navigationTitle("开源许可")
    }
}
