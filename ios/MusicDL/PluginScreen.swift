import SwiftUI
import UniformTypeIdentifiers

struct PluginScreen: View {
    @ObservedObject var plugins: MusicPlugins
    @EnvironmentObject private var client: NativeClient
    @State private var address = ""
    @State private var importing = false
    @State private var pending: OfflinePlugin?
    @State private var busy = false
    @State private var problem: String?
    @State private var removing: String?

    var body: some View {
        Form {
            Section {
                Label(client.networkAvailable ? "网络已连接" : "当前离线", systemImage: "network")
                if let message = problem ?? plugins.diagnosis ?? client.serviceIssue {
                    Text(message).foregroundStyle(.secondary)
                }
                if busy { ProgressView() }
            } header: { Text("服务诊断") }
            Section {
                Button("从文件导入 .codaplugin") { importing = true }
                TextField("HTTPS 直链", text: $address).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                Button("添加插件源 · index.json") { run { try await plugins.index(address); address = "" } }.disabled(address.isEmpty)
                Button("从网址检查安装包") { download(address) }.disabled(address.isEmpty)
            } footer: {
                Text("仅支持离线目录模板，最大 512 KB。不会执行任意脚本，也不会向插件提供网络、文件或账号权限。")
            }
            ForEach(plugins.registry.indexes.keys.sorted(), id: \.self) { url in
                Section(url) {
                    Button("检查更新") { run { try await plugins.index(url) } }
                    ForEach(plugins.registry.indexes[url] ?? [], id: \.id) { offer in
                        Button { download(offer.url, offer) } label: {
                            VStack(alignment: .leading) {
                                Text("\(offer.name) · \(offer.version)")
                                Text(offer.url).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button("移除插件源", role: .destructive) { run { try await plugins.index(url, remove: true) } }
                }
            }
            Section("已安装插件") {
                if plugins.registry.slots.isEmpty { Text("尚未安装").foregroundStyle(.secondary) }
                ForEach(plugins.registry.slots.keys.sorted(), id: \.self) { id in
                    pluginRow(id)
                }
            }
            Section("内置平台") {
                ForEach(client.sources) { source in
                    VStack(alignment: .leading) {
                        Toggle(source.name, isOn: Binding(get: { client.provider.permits(source.id) }, set: { client.enable(source.id, $0) }))
                        Text([source.search ? "搜索" : nil, source.recommend ? "推荐" : nil, source.toplist ? "榜单" : nil, source.userPlaylists ? "个人歌单" : nil].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                        if source.search && client.provider.permits(source.id) {
                            Button("检测搜索服务") { run { await client.checkSearchHealth(source.id) } }.buttonStyle(.borderless)
                            if let health = client.sourceSearchHealth[source.id] { Text(health.message).font(.footnote) }
                        }
                    }
                }
            }
        }.navigationTitle("插件管理").disabled(busy)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            guard let url = try? result.get() else { return }
            run {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                pending = try OfflinePlugin(handle.read(upToCount: PluginArchive.sizeLimit + 1) ?? Data())
            }
        }
        .sheet(isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            if let p = pending {
                NavigationStack {
                    List {
                        LabeledContent("名称", value: p.manifest.name.localized)
                        LabeledContent("作者（自述）", value: p.manifest.author ?? "未知")
                        LabeledContent("版本", value: p.manifest.version)
                        LabeledContent("签名", value: p.signer == nil ? "未签名" : "签名有效，身份未认证")
                        if let key = p.signer { Text(key).font(.caption.monospaced()) }
                        Text("SHA-256\n" + p.hash).font(.caption.monospaced()).textSelection(.enabled)
                        Text("允许在本机匹配目录、提供歌词与定位已导入的音频。不会访问外部网络或凭证。请仅安装信任的内容。")
                        Button("确认安装或更新") {
                            pending = nil
                            run {
                                _ = try await p.invoke("search", "")
                                try plugins.install(p)
                                client.resetService()
                            }
                        }.buttonStyle(.borderedProminent)
                        Button("取消") { pending = nil }
                    }.navigationTitle("检查权限")
                }
            }
        }
        .confirmationDialog("卸载插件和上一版？", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            if let id = removing {
                Button("卸载", role: .destructive) { run { try plugins.remove(id); client.resetService() } }
            }
        }
    }

    @ViewBuilder private func pluginRow(_ id: String) -> some View {
        if let p = plugins.installed[id] {
            Toggle(p.manifest.name.localized, isOn: Binding(get: { plugins.registry.slots[id]?.enabled == true }, set: { _ in
                run { try plugins.toggle(id); client.resetService() }
            }))
            Text("\(p.manifest.version) · \(p.manifest.author ?? "未知作者") · \(p.signer == nil ? "未签名" : "已签名")").font(.caption)
            Button("诊断 \(id)") {
                run {
                    let ids = try JSONDecoder().decode([String].self, from: await p.invoke("search", ""))
                    problem = "目录响应正常，共 \(ids.count) 首。播放需匹配本机文件。"
                }
            }
        } else { Text("\(id) · 文件损坏") }
        if plugins.registry.slots[id]?.previous != nil {
            Button("恢复上一版并停用") { run { try plugins.rollback(id); client.resetService() } }
        }
        Button("卸载 \(id)", role: .destructive) { removing = id }
    }
    private func download(_ url: String, _ offer: PluginOffer? = nil) {
        run { pending = try OfflinePlugin(await MusicPlugins.download(url), expected: offer) }
    }
    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true; problem = nil
        Task { @MainActor in
            defer { busy = false }
            do { try await action() }
            catch let error as NativeError { problem = error.localizedDescription }
            catch let error as PluginManifest.Problem { problem = error.localizedDescription }
            catch is URLError { problem = "下载失败，请检查网络和直链。" }
            catch { problem = "文件损坏、格式不支持或存储不可用，未应用更改。" }
        }
    }
}
