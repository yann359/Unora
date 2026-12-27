import Foundation

/// A registered GoBridge service, never a downloaded script. Account access
/// belongs to the host, separate from the user's public-service switch.
struct NativePlatformPlugin: Identifiable, Hashable {
    enum Login: String { case qr = "官方客户端扫码", apple = "系统音乐授权", spotify = "浏览器授权", none = "暂不支持登录" }
    let source: NativeSource
    let login: Login
    var id: String { source.id }
    var name: String { id == "qq" ? "QQ 音乐" : source.name }
    var supportsProfile: Bool { ["soda","netease","bilibili"].contains(id) }
    var capabilities: [String] {
        [source.search ? "搜索" : nil, source.recommend ? "推荐" : nil, source.toplist ? "榜单" : nil,
         source.userPlaylists || login == .apple ? "个人歌单" : nil, source.lyrics ? "歌词" : nil,
         source.playback ? (id == "spotify" ? "试听或外部播放" : "按授权播放") : nil,
         login == .none ? nil : login.rawValue, supportsProfile || login == .spotify ? "资料" : nil,
         id == "bilibili" || id == "spotify" ? "会员查询" : nil].compactMap { $0 }
    }
    var restriction: String? {
        switch id {
        case "qq": return "尚未接入获批的 QQ 音乐合作授权。公开服务可独立使用。"
        case "kuwo": return "未接入酷我账号授权和个人歌单接口。"
        default: return login == .none ? "此平台尚未接入可验证的官方登录流程。" : nil
        }
    }
    @MainActor func compatibility(_ accounts: MusicAccounts) -> PluginCompatibility {
        if login == .spotify && !accounts.spotifyConfigured || accounts.summary(id).connection == .configurationUnavailable { return .setup }
        return login == .none ? .partial : .supported
    }
    @MainActor func summary(_ client: NativeClient, _ accounts: MusicAccounts) -> MusicAccountSummary {
        client.platformProfiles[id] ?? accounts.summary(id)
    }
    @MainActor func refresh(_ client: NativeClient, _ accounts: MusicAccounts) async {
        guard client.mode == .enhanced, !client.isOfflinePreview, !Task.isCancelled else { return }
        let epoch = client.modeEpoch
        if login == .apple { await accounts.refreshApple(); return }
        if login == .spotify { await accounts.restoreSpotify(); return }
        guard let key = client.cookies[id], !key.isEmpty else { client.platformProfiles[id] = nil; return }
        let current = { client.modeEpoch == epoch && client.cookies[self.id] == key && !Task.isCancelled }
        if supportsProfile {
            let profile = try? await client.request("accounts.profile", params: ["source": .string(id)])
            guard current() else { return }
            if let profile, profile["status"] == .string("expired") {
                client.platformProfiles[id] = MusicAccountSummary(connection: .expired, detail: "平台授权已失效，请重新登录。")
                return
            }
            if let profile, profile["status"] == .string("verified"), !profile["id"].stringValue.isEmpty {
                let name = profile["name"].stringValue
                let plan = profile["plan"].stringValue
                let expiry = profile["expires"].numberValue
                let avatar = URL(string: profile["avatar"].stringValue)
                var detail = "平台已确认账号身份。"
                if source.userPlaylists && client.provider.permits(id) {
                    do {
                        let lists = try await client.userPlaylists(source: id, limit: 1)
                        detail += lists.isEmpty ? "未返回个人歌单。" : "个人歌单可读取。"
                    } catch { detail += "个人歌单暂未验证。" }
                }
                guard current() else { return }
                client.platformProfiles[id] = MusicAccountSummary(connection: .connected, detail: detail,
                    account: name.isEmpty ? nil : name, avatar: avatar?.scheme == "https" ? avatar : nil,
                    userID: profile["id"].stringValue, membership: plan.isEmpty ? nil : plan,
                    validUntil: expiry > 0 ? Date(timeIntervalSince1970: expiry / 1000) : nil)
                return
            }
        }
        guard current() else { return }
        client.platformProfiles[id] = nil
        if source.userPlaylists { await accounts.validateLegacy(source: id, client: client) }
    }

    @MainActor func disconnect(_ client: NativeClient, _ accounts: MusicAccounts) async throws {
        guard client.mode == .enhanced, !client.isOfflinePreview else { throw CancellationError() }
        switch login {
        case .apple: await accounts.disconnectApple()
        case .spotify:
            guard await accounts.disconnectSpotify() else { throw MusicAccountError.storage }
            client.resetService()
        default: try await client.saveCookies([id:""])
        }
        client.platformProfiles[id] = nil
    }

    @MainActor private func require(_ client: NativeClient, _ available: Bool) throws {
        guard client.mode == .enhanced, client.provider.permits(id), available,
              client.platformPlugins.contains(self) else { throw NativeError.message("平台已停用或不支持该功能。") }
    }
    @MainActor func search(_ query: String, in client: NativeClient) async throws -> NativeSearchResult {
        try require(client, source.search)
        return try await client.search(query: query, sources: [id])
    }
    @MainActor func recommendations(in client: NativeClient) async throws -> NativeSearchResult {
        try require(client, source.recommend)
        return try await client.recommendations(sources: [id])
    }
    @MainActor func playlists(page: Int, in client: NativeClient) async throws -> [NativeCollection] {
        try require(client, source.userPlaylists)
        return try await client.userPlaylists(source: id, page: page)
    }
    @MainActor func sync(_ list: NativeCollection, in client: NativeClient) async throws {
        try require(client, source.playlist && list.source == id)
        try await client.importCollection(list)
    }
    @MainActor func favorite(_ song: Song, in model: AppModel) async throws {
        try require(model.client, song.source == id)
        try await model.favorite(song)
    }
    @MainActor func lyrics(_ song: Song, in client: NativeClient) async throws -> String {
        try require(client, source.lyrics && song.source == id)
        return try await client.lyrics(for: song, direct: true).text
    }
    @MainActor func resolve(_ song: Song, in client: NativeClient) async throws -> AssetDescriptor {
        try require(client, source.playback && song.source == id)
        return try await client.resolvePlayback(song, fallback: false)
    }
    @MainActor func check(in client: NativeClient) async throws {
        try require(client, source.search)
        await client.checkSearchHealth(id)
    }
}

extension NativeClient {
    var platformPlugins: [NativePlatformPlugin] {
        guard mode == .enhanced else { return [] }
        let priority = ["soda","netease","spotify","bilibili","qq","apple","kugou","kuwo"]
        var seen: Set<String> = ["local",""]
        let entries = priority.compactMap { id in sources.first { $0.id == id } } + sources
        return entries.compactMap { item in
            guard seen.insert(item.id).inserted else { return nil }
            let login: NativePlatformPlugin.Login
            switch item.id {
            case "spotify": login = .spotify
            case "apple": login = .apple
            case "netease","kugou","bilibili","soda":
                login = qrSources.contains(item.id) || (isOfflinePreview && item.qrLogin) ? .qr : .none
            default: login = .none
            }
            return NativePlatformPlugin(source: item, login: login)
        }
    }
}
