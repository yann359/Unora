import SwiftUI

struct AccountStatusLabel: View {
    @Environment(\.musicAccent) private var accent
    let summary: MusicAccountSummary
    var pendingConfiguration = false
    var body: some View {
        Label(pendingConfiguration ? "待配置" : summary.connection.rawValue, systemImage: summary.connection == .connected ? "checkmark.circle.fill" : summary.connection == .authorizing ? "arrow.trianglehead.2.clockwise" : "circle.dashed")
            .font(.caption).foregroundStyle(summary.connection == .connected ? accent : .secondary)
    }
}

struct AccountDetailScreen: View {
    let source: NativeSource
    @EnvironmentObject private var accounts: MusicAccounts
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var clientID = ""
    @State private var appleOrigin = ""
    @State private var disconnect = false
    @State private var configuringSpotify = false
    @State private var checking = false
    @State private var browserOptions = false
    private var summary: MusicAccountSummary { accounts.summary(source.id) }
    private var canDisconnect: Bool {
        if source.id == "spotify" { return accounts.spotifyConfigured && summary.connection != .disconnected }
        if source.id == "apple" { return summary.connection != .disconnected }
        return !(client.cookies[source.id] ?? "").isEmpty
    }
    var body: some View {
        Form {
            Section {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    Text(source.name).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                    AccountStatusLabel(summary: summary, pendingConfiguration: source.id == "spotify" && !accounts.spotifyConfigured)
                }
                if let url = summary.avatar { AsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { ProgressView() }.frame(width: 48, height: 48).clipShape(Circle()) }
                if let account = summary.account { LabeledContent("账号", value: account) }
                Text(summary.detail).font(.subheadline).foregroundStyle(.secondary)
                if client.isOfflinePreview { Text("界面回归样例不会发起真实系统授权。").font(.caption).foregroundStyle(.secondary) }
            }
            if client.mode == .enhanced { AccountProfiles(source: source) }
            if source.id == "apple" { appleControls }
            else if source.id == "spotify" { spotifyControls }
            else { legacyControls }
            if source.userPlaylists && source.id != "apple" && (source.id == "spotify" ? summary.connection == .connected : canDisconnect) {
                Section { NavigationLink("同步个人歌单") { UserPlaylistsScreen(initialSource: source.id) } }
            }
            if canDisconnect {
                Section { Button("断开连接", role: .destructive) { disconnect = true } }
            }
        }.musicListSurface().navigationTitle(source.name).navigationBarTitleDisplayMode(.inline)
            .task {
                clientID = accounts.spotifyClientID
                appleOrigin = accounts.appleBrowser.origin
                guard !client.isOfflinePreview else { return }
                if source.id == "apple" { await accounts.refreshApple() }
                else if source.id == "spotify", accounts.spotifyConfigured { await accounts.restoreSpotify() }
                else if source.id != "spotify" {
                    do {
                        try await client.loadCookies()
                        if canDisconnect && source.userPlaylists { await accounts.validateLegacy(source: source.id, client: client) }
                    } catch { model.notify("无法读取本机授权，请解锁设备后重试。") }
                }
            }
            .onChange(of: phase) { _, value in
                if value == .active && !client.isOfflinePreview {
                    if source.id == "apple" { Task { await accounts.refreshApple() } }
                    else if source.id == "spotify", accounts.spotifyConfigured { Task { await accounts.restoreSpotify() } }
                }
            }
            .confirmationDialog("断开\(source.name)？本地歌单与播放记录会保留。", isPresented: $disconnect, titleVisibility: .visible) {
                Button("断开连接", role: .destructive) {
                    if source.id == "apple" { Task { await accounts.disconnectApple() } }
                    else if source.id == "spotify" { Task { await accounts.disconnectSpotify() } }
                    else { model.perform { try await client.saveCookies([source.id: ""]) } }
                }
            }
    }

    private var appleControls: some View {
        Group {
            Section("Apple Music 系统授权") {
                LabeledContent("独立授权状态", value: accounts.appleSystemSummary.connection.rawValue)
                Text(accounts.appleSystemSummary.detail).font(.caption).foregroundStyle(.secondary)
                Button(accounts.appleSystemSummary.connection == .connected ? "重新授权 Apple Music" : "连接 Apple Music") { Task { await accounts.connectApple() } }
                    .disabled(client.isOfflinePreview || accounts.appleSystemSummary.connection == .authorizing)
                    .accessibilityIdentifier("apple-system-authorize")
                if accounts.appleSystemSummary.connection == .authorizing || checking { ProgressView("正在检查授权…") }
                Button("验证连接") {
                    checking = true
                    Task {
                        defer { checking = false }
                        if accounts.appleSystemSummary.connection == .disconnected { await accounts.connectApple() }
                        else { await accounts.refreshAppleSystem() }
                    }
                }.disabled(checking || client.isOfflinePreview || accounts.appleSystemSummary.connection == .authorizing)
                Button("打开系统设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Text("使用这台 iPhone 的音乐账号。首次连接时，请允许Unora 访问媒体与 Apple Music。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("音乐资料") {
                NavigationLink("同步资料、查看歌单与搜索歌曲") { AppleMusicLibraryScreen() }
                    .disabled(client.isOfflinePreview || summary.connection != .connected)
                Text("仅在实际授权范围内读取资料。歌单导入仍在“音乐库 → 自建歌单 → 导入其他软件的歌单 → Apple Music”中确认，不会直接覆盖原有歌单。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
            DisclosureGroup("浏览器连接与开发者配置", isExpanded: $browserOptions) {
                LabeledContent("授权状态", value: accounts.appleBrowser.summary.connection == .connected ? "连接成功" : accounts.appleBrowser.summary.connection.rawValue)
                    .accessibilityIdentifier("apple-browser-state")
                if !accounts.usesAppleBrowser { Text(accounts.appleBrowser.summary.detail).font(.caption).foregroundStyle(.secondary) }
                Button("通过浏览器连接 Apple Music") { Task { await accounts.connectAppleBrowser(); model.notify(accounts.appleBrowser.summary.detail) } }
                    .disabled(client.isOfflinePreview || accounts.appleBrowser.summary.connection == .authorizing || accounts.appleBrowser.hasPending)
                    .accessibilityIdentifier("apple-browser-connect")
                if accounts.appleBrowser.hasPending {
                    Button("取消授权") { Task { await accounts.appleBrowser.cancel() } }.disabled(client.isOfflinePreview)
                } else {
                    Button("重新授权") { Task { await accounts.reauthorizeAppleBrowser(); model.notify(accounts.appleBrowser.summary.detail) } }.disabled(client.isOfflinePreview)
                    Button("验证已有浏览器连接") {
                        checking = true
                        Task {
                            defer { checking = false }
                            await accounts.appleBrowser.restore(explicit: true)
                            model.notify(accounts.appleBrowser.summary.detail)
                        }
                    }.disabled(client.isOfflinePreview || checking)
                }
                Text("打开系统浏览器后，请在网页点击继续，由 Apple 官方页面处理账号、密码和双重认证。授权后返回 App 校验；若浏览器未自动返回，请点击网页的返回按钮。网页授权不等于原生完整歌曲播放权限。")
                    .font(.caption).foregroundStyle(.secondary)
                if AppleMusicBrowser.validOrigin(accounts.appleBrowser.origin), let url = URL(string: accounts.appleBrowser.origin + "/disconnect") {
                    Link("在浏览器撤销此网站的音乐授权", destination: url)
                }

                LabeledContent("当前构建", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "未知")
                TextField("HTTPS 授权服务地址", text: $appleOrigin).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .accessibilityIdentifier("apple-relay-origin")
                Button("保存服务地址") { Task { await accounts.configureAppleBrowser(appleOrigin) } }
                    .disabled(client.isOfflinePreview || summary.connection == .authorizing)
                Text("仅填写你自己部署或信任的服务域名，例如 https://music.example.com。该服务将处理音乐访问令牌；不要使用陌生地址。需要 Apple Developer Program、Media ID 和服务器端密钥；密钥、密码和 Token 均不应填在此处。未配置时会明确显示服务不可用。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            }
        }
    }
    private var spotifyControls: some View {
        Group {
            Section("官方浏览器授权") {
                if summary.connection == .authorizing { Button("取消授权") { accounts.cancelSpotify() } }
                else {
                    Button(summary.connection == .connected ? "重新授权 Spotify" : "连接 Spotify") { Task { await accounts.connectSpotify() } }
                        .disabled(client.isOfflinePreview || !accounts.spotifyConfigured)
                    if accounts.spotifyConfigured { Button(checking ? "正在验证…" : "验证连接") {
                        checking = true
                        Task {
                            defer { checking = false }
                            await accounts.restoreSpotify()
                            model.notify(accounts.summary("spotify").connection == .disconnected ? "请先连接 Spotify，再验证账号。" : accounts.summary("spotify").detail)
                        }
                    }.disabled(client.isOfflinePreview || checking) }
                }
                if !accounts.spotifyConfigured {
                    Text("可继续使用其他来源。此版本需要开发者先启用 Spotify 登录。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Link("在 Spotify 管理应用授权", destination: URL(string: "https://www.spotify.com/account/apps/")!)
            }
            Section { DisclosureGroup("开发者配置", isExpanded: $configuringSpotify) {
                TextField("Spotify Client ID", text: $clientID).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityIdentifier("spotify-client-id")
                Text("无需填写 Client Secret、Token 或密码。若尚无开发者应用，可保持未配置。")
                    .font(.caption).foregroundStyle(.secondary)
                LabeledContent("回调地址") { Text(SpotifyConfiguration.redirect).font(.caption).textSelection(.enabled) }
                Button("保存 Client ID") { Task { await accounts.configureSpotify(clientID: clientID) } }
                    .disabled(client.isOfflinePreview || summary.connection == .authorizing || !SpotifyConfiguration(clientID: clientID.trimmingCharacters(in: .whitespacesAndNewlines)).isValid)
                Link("Spotify Developer Dashboard", destination: URL(string: "https://developer.spotify.com/dashboard")!)
                Text("在自己应用的 Dashboard 中登记此完整回调地址，并添加 Bundle ID 及获准测试用户。若后台不接受原生回调或账户不满足开发模式要求，请保持待配置；不要填写其他应用的 Client ID。")
                    .font(.caption).foregroundStyle(.secondary)
            } }
        }
    }
    private var legacyControls: some View {
        Group {
            Section("账号连接") {
                if client.qrSources.contains(source.id) {
                    NavigationLink(canDisconnect ? "重新扫码授权" : "扫码或本机授权") { QRLoginScreen(source: source.id, name: source.name) }
                    Text("请在官方客户端确认。兼容扫码受平台支持范围影响，确认后会单独检查可读取的数据。")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(source.id == "qq" ? "此版本未取得 QQ 音乐合作授权，暂不支持官方登录。仍可使用公开搜索。" :
                         source.id == "kuwo" ? "酷我暂未提供可验证的账号与个人歌单连接。可继续使用公开音乐服务。" :
                         "该来源暂未开放可用的应用内授权。")
                }
                Button("验证连接") { Task { await accounts.validateLegacy(source: source.id, client: client) } }
                    .disabled(!canDisconnect || !source.userPlaylists || summary.connection == .authorizing || client.isOfflinePreview)
                if canDisconnect {
                    Text("歌单可读不代表收藏或会员播放资格。歌曲可用性在实际播放时检查。").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section {
                DisclosureGroup("高级设置") {
                    NavigationLink("管理旧版授权") { CookieScreen(source: source) }
                }
            }
        }
    }
}

extension NativeSource {
    var capabilityDescription: String {
        [search ? "搜索" : nil, album ? "专辑" : nil, playlist ? "歌单" : nil, recommend ? "推荐" : nil,
         toplist ? "排行榜" : nil, category ? "分类" : nil, userPlaylists ? "账号歌单" : nil,
         id == "apple" || id == "spotify" ? "可用时的预览音频" : "音频能力依来源与账号权限"].compactMap { $0 }.joined(separator: " · ")
    }
}
