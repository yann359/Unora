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
    @State private var operation: Task<Void, Never>?
    @State private var reports = [String: String]()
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
                Button("添加 Coda 社区索引") { run { try await plugins.index(MusicPlugins.community); reports.removeAll() } }
                Button("从文件导入 .codaplugin") { importing = true }
                TextField("HTTPS 直链", text: $address).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                Button("添加插件源 · index.json") { run { try await plugins.index(address); reports.removeAll(); address = "" } }.disabled(address.isEmpty)
                Button("从网址检查安装包") { download(address) }.disabled(address.isEmpty)
            } footer: {
                Text("索引上限 1 MB，可浏览第三方目录。外部安装限 512 KB 离线模板。不会执行任意脚本，也不会向插件提供网络、文件或账号权限。")
            }
            ForEach(plugins.registry.indexes.keys.sorted(), id: \.self) { url in
                Section {
                    DisclosureGroup(url == MusicPlugins.community ? "Coda 社区 · \(plugins.registry.indexes[url]?.count ?? 0) 个插件" : url) {
                        Button("检查更新") { run { try await plugins.index(url); reports.removeAll() } }
                        ForEach(plugins.registry.indexes[url] ?? [], id: \.id) { offer in
                            Button { download(offer.url, offer) } label: {
                                VStack(alignment: .leading) {
                                    Text("\(offer.name) · \(offer.version)")
                                    Text(reports[offer.url + (offer.sha256 ?? "")] ?? offer.issue.map { "插件损坏 · " + $0 } ?? "索引可读 · 点按验证安装包")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    Button("移除插件源", role: .destructive) { run { try await plugins.index(url, remove: true) } }
                }
            }
            Section {
                ForEach(client.platformPlugins) { plugin in
                    NativePluginRow(plugin: plugin)
                }
            } header: { Text("原生平台插件") } footer: {
                Text("随 Unora 更新与回退。关闭平台不退出账号。")
            }
            Section("已安装插件") {
                if plugins.registry.slots.isEmpty { Text("尚未安装").foregroundStyle(.secondary) }
                ForEach(plugins.registry.slots.keys.sorted(), id: \.self) { id in
                    pluginRow(id)
                }
            }
        }.navigationTitle("插件管理").disabled(busy)
        .onDisappear { operation?.cancel() }
        .onChange(of: client.mode) { _, mode in
            if mode != .enhanced { operation?.cancel(); pending = nil }
        }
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
                                try Task.checkCancellation()
                                guard client.mode == .enhanced else { return }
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
        run {
            let key = url + (offer?.sha256 ?? "")
            if let issue = offer?.issue { problem = "插件损坏 · " + issue; return }
            let data = try await MusicPlugins.download(url)
            try Task.checkCancellation()
            do {
                pending = try OfflinePlugin(data, expected: offer)
                reports[key] = PluginCompatibility.supported.rawValue
            } catch {
                let (state, reason) = PluginCompatibility.failure(error)
                reports[key] = state.rawValue + " · " + reason
                problem = reports[key]
            }
        }
    }
    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy, client.mode == .enhanced else { return }
        busy = true; problem = nil
        operation = Task { @MainActor in
            defer { busy = false }
            do { try Task.checkCancellation(); try await action() }
            catch is CancellationError { return }
            catch let error as PluginArchive.Failure { problem = error.localizedDescription }
            catch let error as NativeError { problem = error.localizedDescription }
            catch let error as PluginManifest.Problem { problem = error.localizedDescription }
            catch let error as URLError { problem = "连接失败（\(error.errorCode)）· \(error.localizedDescription)" }
            catch { problem = "文件损坏、格式不支持或存储不可用，未应用更改。" }
        }
    }
}
