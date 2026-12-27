import SwiftUI

private struct PlatformBrand {
    let symbol: String
    let colors: [Color]
    init(_ id: String) {
        let palette: (String, [Int])
        switch id {
        case "soda": palette = ("music.note", [0x77846b,0x393e38,0x141b18])
        case "netease": palette = ("opticaldisc", [0xe9746a,0xd8372d,0xb52f49])
        case "spotify": palette = ("s.circle", [0x53b975,0x268c53,0x19653d])
        case "bilibili": palette = ("play.tv", [0xc0879d,0x886776,0x604655])
        case "qq": palette = ("music.note", [0x88b54c,0x438b55,0x007963])
        case "youtube-music": palette = ("play.circle", [0x7d404a,0x48262e,0x21161d])
        case "apple": palette = ("apple.logo", [0xea708a,0xd53658,0xad2040])
        case "kugou": palette = ("k.circle", [0x488edf,0x1b75ce,0x104d99])
        case "kuwo": palette = ("waveform", [0xe6a42f,0xc26912,0x99431b])
        case "migu": palette = ("music.mic", [0x4daabf,0x307d99,0x35487a])
        case "joox": palette = ("headphones", [0x489b79,0x24684f,0x173a35])
        default: palette = ("music.note.list", [0x9387cd,0x69579b,0x453362])
        }
        symbol = palette.0
        colors = palette.1.map { value in
            Color(red: Double(value >> 16)/255, green: Double((value >> 8) & 255)/255, blue: Double(value & 255)/255)
        }
    }
}

private struct AccountCard: View {
    let id: String
    let name: String
    let summary: MusicAccountSummary
    let enabled: Bool
    var available = true
    var toggle: ((Bool) -> Void)? = nil
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .subheadline) private var avatarSize: CGFloat = 38
    private var connected: Bool { summary.connection == .connected }
    private var caption: String {
        if !available { return "暂不支持 · 未接入官方服务" }
        if connected { return (summary.account ?? "已登录") + " · " + (summary.membership ?? "会员状态未知") }
        return summary.connection == .disconnected ? "未登录" : summary.connection.rawValue
    }
    private var placeholder: some View {
        Circle().fill(.white.opacity(0.12))
            .overlay { Circle().stroke(.white.opacity(0.72), style: StrokeStyle(lineWidth: 1.3, dash: [3,2])) }
            .overlay { Image(systemName: "person.fill").font(.subheadline) }
    }
    var body: some View {
        let brand = PlatformBrand(id)
        HStack(spacing: 11) {
            Group {
                if connected, let url = summary.avatar {
                    AsyncImage(url: url) { image in
                        if let value = image.image { value.resizable().scaledToFill() }
                        else { placeholder }
                    }.clipShape(Circle()).overlay { Circle().stroke(.white.opacity(0.86), lineWidth: 1) }
                } else { placeholder }
            }
            .frame(width: min(avatarSize, 58), height: min(avatarSize, 58))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: brand.symbol).font(.footnote.bold())
                    Text(name).font(.subheadline.bold())
                }
                HStack(spacing: 5) {
                    if connected {
                        Circle().fill(.green).frame(width: 9, height: 9)
                            .overlay { Circle().stroke(.white, lineWidth: 1.4) }
                            .accessibilityLabel("已验证")
                    }
                    Text(caption).font(.caption).foregroundStyle(.white.opacity(0.96))
                        .lineLimit(size.isAccessibilitySize ? nil : 2)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if let toggle {
                Button { toggle(!enabled) } label: {
                    Image(systemName: enabled ? "checkmark" : "minus").font(.caption.bold())
                        .foregroundStyle(enabled ? Color.red : .white)
                        .frame(width: 22, height: 22)
                        .background(enabled ? Color.white : Color.black.opacity(0.26), in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(name + (enabled ? "已启用，点按停用" : "已停用，点按启用"))
                .accessibilityIdentifier("coda-switch-" + id)
                .sensoryFeedback(.selection, trigger: enabled)
            } else if !available {
                Image(systemName: "minus.circle.fill").padding(.horizontal,12).opacity(0.65)
            }
        }
        .padding(.leading, 12).padding(.trailing, 3).padding(.vertical, 8)
        .frame(minHeight: 60).foregroundStyle(.white)
        .background {
            ZStack {
                LinearGradient(colors: brand.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.white.opacity(0.16), .clear, .black.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                if id == "qq" {
                    RadialGradient(colors: [.yellow.opacity(0.62),.clear], center: .topTrailing, startRadius: 0, endRadius: 100)
                }
                Color.black.opacity(contrast == .increased ? 0.32 : 0.10)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}

struct EnhancedAccountsScreen: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var expanded = false
    @State private var showLogin = false
    @State private var selected: NativePlatformPlugin?
    private var plugins: [NativePlatformPlugin] { client.platformPlugins }
    private let primary = ["soda","netease","spotify","bilibili","qq","youtube-music","apple","kugou","kuwo"]
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(primary, id: \.self) { id in
                    if let platform = plugins.first(where: { $0.id == id }) { row(platform) }
                    else if id == "youtube-music" {
                        AccountCard(id: id, name: "YouTube Music", summary: MusicAccountSummary(), enabled: false, available: false)
                    }
                }
                let extra = plugins.filter { !primary.contains($0.id) }
                if !extra.isEmpty {
                    DisclosureGroup(isExpanded: $expanded) {
                        VStack(spacing: 10) { ForEach(extra) { row($0) } }.padding(.top, 8)
                    } label: { Text("更多平台 · \(extra.count)").font(.subheadline.weight(.medium)) }
                    .padding(.vertical, 6).tint(Color.secondary)
                    .animation(reduced ? nil : .smooth(duration: 0.3), value: expanded)
                }
                if let issue = client.serviceIssue { Text(issue).font(.footnote).foregroundStyle(.secondary) }
                actions
            }.padding(.horizontal,16).padding(.vertical,12)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("账号管理").navigationBarTitleDisplayMode(.large)
        .navigationDestination(item: $selected) { platform in EnhancedAccountDetail(plugin: platform) }
        .sheet(isPresented: $showLogin) { LoginPicker() }
        .task {
            guard !client.isOfflinePreview else { return }
            try? await client.loadCookies()
            for plugin in plugins where client.cookies[plugin.id]?.isEmpty == false && plugin.supportsProfile {
                guard !Task.isCancelled else { return }
                await plugin.refresh(client, accounts)
            }
        }
    }

    private func row(_ plugin: NativePlatformPlugin) -> some View {
        let enabled = client.provider.permits(plugin.id)
        return AccountCard(id: plugin.id, name: plugin.name, summary: plugin.summary(client, accounts), enabled: enabled,
                           toggle: { client.enable(plugin.id, $0) })
            .background(alignment: .leading) { Color.clear }
            .overlay {
                HStack(spacing: 0) {
                    Button { selected = plugin } label: { Color.clear.contentShape(Rectangle()) }
                        .buttonStyle(.plain).accessibilityLabel(plugin.name + "账号详情")
                        .accessibilityIdentifier("coda-detail-" + plugin.id)
                    Color.clear.frame(width: 52).allowsHitTesting(false)
                }
            }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { showLogin = true } label: { action("登录账号", "person.badge.plus") }
                .accessibilityIdentifier("coda-login")
            Divider().padding(.leading,40)
            NavigationLink { ConnectedAccounts() } label: { action("管理已登录账号", "person.2") }
            Divider().padding(.leading,40)
            NavigationLink { AccountBackupScreen() } label: { action("账号备份与恢复", "lock.shield") }
            Divider().padding(.leading,40)
            NavigationLink { PluginScreen(plugins: client.plugins) } label: { action("插件管理", "puzzlepiece.extension") }
        }.foregroundStyle(Color.red).buttonStyle(.plain).padding(.horizontal,18)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24))
    }
    private func action(_ text: String, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).frame(maxWidth: .infinity, minHeight: 53, alignment: .leading).contentShape(Rectangle())
    }
}

private struct ConnectedAccounts: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    var body: some View {
        let active = client.platformPlugins.filter {
            $0.summary(client, accounts).connection != .disconnected || client.cookies[$0.id]?.isEmpty == false ||
            ((try? AccountSlot.list($0.id).isEmpty) == false)
        }
        List {
            ForEach(active) { plugin in
                NavigationLink { EnhancedAccountDetail(plugin: plugin) } label: {
                    LabeledContent(plugin.name, value: plugin.summary(client, accounts).connection.rawValue)
                }
            }
        }.overlay { if active.isEmpty { ContentUnavailableView("还没有登录账号", systemImage: "person.crop.circle") } }
            .navigationTitle("管理已登录账号")
    }
}

private struct LoginPicker: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(client.platformPlugins.filter { $0.login != .none }) { plugin in
                    NavigationLink {
                        AuthorizationFlow(plugin: plugin)
                    } label: {
                        HStack(spacing: 12) {
                            let brand = PlatformBrand(plugin.id)
                            Image(systemName: brand.symbol).foregroundStyle(.white).font(.headline)
                                .frame(width: 38, height: 38)
                                .background(LinearGradient(colors: brand.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                            in: RoundedRectangle(cornerRadius: 11))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(plugin.name).font(.headline)
                                Text(plugin.compatibility(accounts) == .setup ? "需要先配置授权" : plugin.login.rawValue)
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }.accessibilityIdentifier("coda-authorize-" + plugin.id)
                }
            }.navigationTitle("登录账号")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }.presentationDragIndicator(.visible)
    }
}

private struct AuthorizationFlow: View {
    let plugin: NativePlatformPlugin
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    @Environment(\.openURL) private var openURL
    @State private var attempt = 0
    @State private var started = false
    @State private var working = false
    @State private var webTask: Task<Void, Never>?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        if plugin.login == .qr {
            QRLoginScreen(source: plugin.id, name: plugin.name)
        } else {
            let info = accounts.summary(plugin.id)
            Form {
                Section {
                    if working || info.connection == .authorizing { ProgressView("正在连接 \(plugin.name)…") }
                    if plugin.login == .spotify && !accounts.spotifyConfigured {
                        Text("此版本尚未配置 Spotify 官方应用和回调地址。请在高级设置中完成授权配置。")
                    } else {
                        Text(info.detail)
                        if !working { Button("重新授权") { started = false; attempt += 1 } }
                    }
                    if plugin.login == .apple {
                        Button("打开系统权限设置") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        if AppleMusicBrowser.validOrigin(accounts.appleBrowser.origin) {
                            Button("改用浏览器授权") {
                                webTask?.cancel()
                                webTask = Task { await accounts.reauthorizeAppleBrowser() }
                            }.disabled(working || accounts.appleBrowser.hasPending)
                        }
                    }
                    NavigationLink("高级设置") { AccountDetailScreen(source: plugin.source) }
                }
            }
            .navigationTitle(plugin.name)
            .task(id: attempt) {
                guard !started, client.mode == .enhanced, !client.isOfflinePreview else { return }
                started = true
                working = true
                defer { working = false }
                if plugin.login == .apple { await accounts.connectEnhancedApple() }
                else if plugin.login == .spotify && accounts.spotifyConfigured { await accounts.connectSpotify() }
            }
            .onChange(of: phase) { _, value in
                if value == .active && !working && plugin.login == .apple && !accounts.appleBrowser.hasPending {
                    Task { await plugin.refresh(client, accounts) }
                }
            }
            .onDisappear {
                webTask?.cancel()
                if plugin.login == .spotify && working { accounts.cancelSpotify() }
                if plugin.login == .apple && accounts.appleBrowser.hasPending {
                    Task { await accounts.appleBrowser.cancel() }
                }
            }
        }
    }
}

struct EnhancedAccountDetail: View {
    let plugin: NativePlatformPlugin
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    @State private var confirm = false
    @State private var problem: String?
    @State private var refreshing = false
    private var info: MusicAccountSummary { plugin.summary(client, accounts) }
    private var saved: Bool { info.connection == .connected || client.cookies[plugin.id]?.isEmpty == false }
    var body: some View {
        List {
            Section {
                AccountCard(id: plugin.id, name: plugin.name, summary: info, enabled: client.provider.permits(plugin.id))
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section("账号详情") {
                if let name = info.account { LabeledContent("昵称", value: name) }
                if let id = info.userID { LabeledContent("用户 ID", value: id) }
                LabeledContent("授权状态", value: info.connection.rawValue)
                LabeledContent("会员类型", value: info.membership ?? "会员状态未知")
                if let date = info.validUntil { LabeledContent("会员有效期", value: date.formatted(date: .abbreviated, time: .omitted)) }
                LabeledContent("完整播放", value: info.catalogAccess.map { $0 ? "有目录资格，逐曲确认" : "无目录资格" } ?? "逐曲确认")
                Text(plugin.restriction ?? info.detail).font(.footnote).foregroundStyle(.secondary)
                if let problem { Text(problem).foregroundStyle(.secondary) }
                if plugin.login != .none {
                    NavigationLink(saved ? "重新授权" : "登录账号") { AuthorizationFlow(plugin: plugin) }
                }
                if saved || info.connection == .expired {
                    Button(refreshing ? "正在验证…" : "验证当前授权") {
                        Task { refreshing = true; await plugin.refresh(client, accounts); refreshing = false }
                    }.disabled(refreshing)
                }
            }
            Section("音乐资料") {
                if plugin.source.userPlaylists || plugin.id == "apple" {
                    NavigationLink("我的歌单") { UserPlaylistsScreen(initialSource: plugin.id) }
                        .disabled(!saved || !client.provider.permits(plugin.id))
                } else { LabeledContent("我的歌单", value: "暂不支持") }
                if let list = client.collections.first(where: { $0.name == "我喜欢的音乐" }) {
                    NavigationLink("我的收藏 · 本机") { CollectionDetailScreen(collection: list, kind: "collection") }
                } else { LabeledContent("我的收藏 · 本机", value: "暂无歌曲") }
            }
            NavigationLink("切换账号") {
                Form { AccountProfiles(source: plugin.source) }.navigationTitle("切换账号")
            }
            NavigationLink("高级设置") { AccountDetailScreen(source: plugin.source) }
            if saved || info.connection == .expired || info.connection == .unverified {
                Button("退出登录", role: .destructive) { confirm = true }
            }
        }.navigationTitle(plugin.name).navigationBarTitleDisplayMode(.inline)
            .task(id: client.cookies[plugin.id]) {
                if client.cookies[plugin.id]?.isEmpty == false { await plugin.refresh(client, accounts) }
            }
            .confirmationDialog("断开当前会话？本机单独保存的账号副本与歌单将保留。", isPresented: $confirm, titleVisibility: .visible) {
                Button("退出登录", role: .destructive) {
                    Task {
                        do { try await plugin.disconnect(client, accounts) }
                        catch { problem = "未能断开授权，请解锁设备后重试。" }
                    }
                }
            }
    }
}

struct NativePluginRow: View {
    let plugin: NativePlatformPlugin
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    @State private var check: Task<Void, Never>?
    var body: some View {
        let enabled = client.provider.permits(plugin.id)
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { enabled }, set: { client.enable(plugin.id, $0) })) {
                Text(plugin.name).font(.headline)
                Text(plugin.compatibility(accounts).rawValue).font(.caption).foregroundStyle(.secondary)
            }
            Text(plugin.capabilities.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
            if enabled && plugin.source.search {
                Button("检测搜索服务") {
                    check?.cancel()
                    check = Task { try? await plugin.check(in: client) }
                }.buttonStyle(.borderless).font(.footnote)
                if let result = client.sourceSearchHealth[plugin.id] { Text(result.message).font(.footnote) }
            }
        }.padding(.vertical, 3).onDisappear { check?.cancel() }
    }
}
