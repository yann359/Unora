import SwiftUI

struct AccountSlot: Codable, Identifiable {
    let id: UUID
    let label: String
    let platform: String
    private var key: String { platform + "." + id.uuidString }
    var legacy: DeviceKeychain<String> { DeviceKeychain(service: "com.guohuiyuan.musicdl.profiles", account: key) }
    var spotify: DeviceKeychain<SpotifyTokens> { DeviceKeychain(service: "com.guohuiyuan.musicdl.profiles.spotify", account: key) }
    static func index(_ source: String) -> DeviceKeychain<[Self]> {
        DeviceKeychain(service: "com.guohuiyuan.musicdl.profiles.index", account: source)
    }
    static func list(_ source: String) throws -> [Self] {
        (try index(source).read() ?? []).filter { $0.platform == source }
    }
    func remove() throws {
        if platform == "spotify" { try spotify.remove() } else { try legacy.remove() }
        try Self.index(platform).write(Self.list(platform).filter { $0.id != id })
    }
}

extension AccountConnection {
    func status(for source: NativeSource) -> String {
        switch self {
        case .connected: return "已授权"
        case .authorizing: return "正在连接"
        case .expired: return "授权已过期"
        case .unverified, .credentialSaved: return "需要重新验证"
        case .unavailable, .failed: return "平台暂不可用"
        case .configurationUnavailable: return "当前版本暂不支持"
        case .disconnected:
            return ["apple", "spotify", "netease", "kugou", "soda", "bilibili"].contains(source.id) ? "未连接" : "当前版本暂不支持"
        }
    }
}

struct AccountProfiles: View {
    let source: NativeSource
    var backup = false
    @EnvironmentObject private var accounts: MusicAccounts
    @EnvironmentObject private var client: NativeClient
    @State private var slots: [AccountSlot] = []
    @State private var name = ""
    @State private var progress = false
    @State private var problem: String?
    @State private var target: AccountSlot?
    private var platform: String { source.id }
    private var active: Bool {
        platform == "spotify" ? accounts.summary(platform).connection == .connected : client.cookies[platform]?.isEmpty == false
    }
    var body: some View {
        Section {
            LabeledContent("连接状态", value: accounts.summary(platform).connection.status(for: source))
            if platform == "apple" {
                Text("使用系统媒体账号。请在系统设置中切换后重新验证。")
            } else {
                ForEach(slots) { slot in
                    HStack {
                        Button(slot.label) { target = slot }.buttonStyle(.borderless)
                        Spacer()
                        Menu {
                            Button("移除保存的授权", role: .destructive) { perform { try slot.remove() } }
                        } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44) }
                    }
                }
                if active {
                    TextField("为当前账号取名", text: $name)
                    Button(backup ? "创建加密备份" : "将当前授权保存到钥匙串") { perform { try save() } }
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 32)
                }
            }
            if progress { ProgressView() }
            if let problem { Text(problem).font(.caption).foregroundStyle(.secondary) }
        } header: { Text(backup ? source.name : "本机账号") } footer: {
            if platform != "apple" {
                Text("保存后再连接另一个账号。点名称可切换并重新验证。断开当前账号不会删除已保存授权，如需完全退出也请移除对应副本。")
            }
        }
        .disabled(progress || client.isOfflinePreview || accounts.summary(platform).connection == .authorizing)
        .task { perform {} }
        .confirmationDialog("替换当前会话？请先保存需要保留的账号。", isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), titleVisibility: .visible) {
            if let slot = target {
                Button((backup ? "恢复并验证 " : "切换到 ") + slot.label) {
                    perform {
                        guard slot.platform == platform else { throw MusicAccountError.storage }
                        if platform == "spotify" {
                            try await accounts.activate(slot)
                            guard client.mode == .enhanced else { return }
                            client.resetService()
                        } else {
                            guard let value = try slot.legacy.read(), !value.isEmpty else { throw MusicAccountError.storage }
                            try await client.saveCookies([platform: value])
                            if let plugin = client.platformPlugins.first(where: { $0.id == platform }) {
                                await plugin.refresh(client, accounts)
                            }
                        }
                    }
                }
            }
        }
    }
    private func save() throws {
        let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var entries = try AccountSlot.list(platform)
        guard !entries.contains(where: { $0.label == label }) else { throw NativeError.message("这个名称已使用，请换一个。") }
        let slot = AccountSlot(id: UUID(), label: label, platform: platform)
        if platform == "spotify" {
            try accounts.saveSpotify(to: slot)
        } else {
            let vault = DeviceKeychain<[String: String]>(service: "com.guohuiyuan.musicdl.accounts", account: "provider-sessions")
            guard let value = try vault.read()?[platform], !value.isEmpty else { throw MusicAccountError.storage }
            try slot.legacy.write(value)
        }
        entries.append(slot)
        do { try AccountSlot.index(platform).write(entries) }
        catch { try? slot.remove(); throw error }
        name = ""
    }
    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !progress else { return }
        progress = true; problem = nil
        Task { @MainActor in
            defer { progress = false }
            do {
                guard client.mode == .enhanced else { return }
                try await action()
                slots = try AccountSlot.list(platform)
            } catch let error as NativeError { problem = error.localizedDescription }
            catch { problem = "账号操作未完成，请检查授权状态或解锁设备后重试。" }
        }
    }
}

/// AccountSlot uses a provider + UUID key with ThisDeviceOnly protection.
/// Restoring always prompts and revalidates, never exports or merges credentials.
struct AccountBackupScreen: View {
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var accounts: MusicAccounts
    var body: some View {
        Form {
            Section {
                Label("仅保存在这台设备的钥匙串", systemImage: "lock.shield")
                Text("选择平台，为当前授权命名后备份。恢复时点按备份名称并确认，授权过期需重新登录。备份与切换账号使用同一组加密副本。")
                Text("无法跨设备迁移。Apple Music 系统权限和网页会话不备份。退出后如不再需要副本，请单独移除。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("选择平台") {
                ForEach(client.platformPlugins.filter { $0.id != "apple" }) { plugin in
                    NavigationLink(plugin.name) {
                        Form {
                            AccountProfiles(source: plugin.source, backup: true)
                            if client.cookies[plugin.id]?.isEmpty != false && plugin.summary(client, accounts).connection != .connected {
                                Text("当前没有可备份的登录会话。")
                            }
                        }.navigationTitle(plugin.name)
                    }
                }
            }
        }.navigationTitle("账号备份与恢复").navigationBarTitleDisplayMode(.inline)
    }
}
