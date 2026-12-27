import Foundation
import Combine

struct PluginOffer: Codable {
    let id, name, version, url: String
    let sha256: String?
}

enum PluginCompatibility: String {
    case supported = "已兼容", partial = "部分兼容", needsHost = "需要更新宿主"
    case setup = "缺少授权配置", unsupported = "暂不支持", broken = "插件损坏"
}

enum PluginTransfer {
    case index, package
    var limit: Int { self == .index ? 1024 * 1024 : PluginArchive.sizeLimit }
    var overflow: NativeError { .message(self == .index ? "索引超过 1 MB。" : "暂不支持超过 512 KB 的插件包。") }

    func validate(_ status: Int, length: Int64) throws {
        guard status == 200 else {
            let reason: String
            switch status {
            case 300...399: reason = "重定向不安全或次数过多，请使用最终 HTTPS 直链"
            case 401, 403: reason = "服务器拒绝访问，请使用无需登录的公开地址"
            case 404: reason = "文件不存在，请核对分支和路径"
            case 429: reason = "服务器限流，请稍后重试"
            case 500...599: reason = "源服务器暂时不可用，请稍后重试"
            default: reason = "未返回完整文件"
            }
            throw NativeError.message("HTTP \(status) · \(reason)。")
        }
        guard length <= limit else { throw overflow }
    }

    // Same repository, ref and path only. No credentials, mirrors, or retry on
    // authorization errors, redirect violations, bad hashes or excessive size.
    func contentsRequest(for url: URL) -> URLRequest? {
        let base = "https://raw.githubusercontent.com/GJY1026/coda-plugins/main/"
        guard url.absoluteString.hasPrefix(base) else { return nil }
        let path = String(url.absoluteString.dropFirst(base.count))
        if self == .index {
            guard path == "index.json" else { return nil }
        } else {
            guard path.range(of: #"^plugins/[a-z0-9-]{1,64}\.codaplugin$"#, options: .regularExpression) != nil else { return nil }
        }
        guard let endpoint = URL(string: "https://api.github.com/repos/GJY1026/coda-plugins/contents/" + path + "?ref=main") else { return nil }
        var request = URLRequest(url: endpoint)
        request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        return request
    }

    static func url(_ input: String) throws -> URL {
        let address = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.joined()
        guard !address.contains(where: { $0.isWhitespace }), address.utf8.count <= 2048, let url = URL(string: address), url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(), host.contains("."), !host.hasSuffix(".local"),
              !host.hasSuffix(".localhost"), host.last?.isLetter == true, !host.hasPrefix("0x"),
              url.user == nil, url.password == nil, url.port == nil, url.query == nil, url.fragment == nil else {
            throw NativeError.message("请使用不含账号或参数的 HTTPS 直链。")
        }
        return url
    }
}

private final class PluginRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let from = response.url?.host?.lowercased(), let address = request.url?.absoluteString,
              let to = try? PluginTransfer.url(address).host?.lowercased(),
              from == to || (from == "github.com" && to == "raw.githubusercontent.com"),
              (task.taskDescription?.count ?? 0) < 3 else { completionHandler(nil); return }
        task.taskDescription = (task.taskDescription ?? "") + "+"
        completionHandler(request)
    }
}

@MainActor final class MusicPlugins: ObservableObject {
    struct Slot: Codable {
        var current: Data
        var previous: Data?
        var enabled: Bool
        var hash: String
        var previousHash: String?
    }
    struct Registry: Codable {
        var slots = [String: Slot]()
        var indexes = [String: [PluginOffer]]()
    }
    @Published private(set) var registry = Registry()
    @Published private(set) var installed = [String: OfflinePlugin]()
    @Published var diagnosis: String?
    private let file: URL
    private var unreadable = false
    init(file: URL? = nil) {
        self.file = file ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("OfflinePlugins-v1.json")
        guard FileManager.default.fileExists(atPath: self.file.path) else { return }
        do { registry = try JSONDecoder().decode(Registry.self, from: Data(contentsOf: self.file)) }
        catch { diagnosis = "插件列表读取失败，已暂停写入。"; unreadable = true; return }
        for (id, slot) in registry.slots {
            if let p = try? OfflinePlugin(slot.current), p.hash == slot.hash, p.manifest.id == id { installed[id] = p }
            else { diagnosis = "有插件损坏，已隔离。请回退或卸载。" }
        }
    }
    var enabled: [OfflinePlugin] {
        registry.slots.keys.sorted().compactMap { registry.slots[$0]?.enabled == true ? installed[$0] : nil }
    }
    private func save(_ next: Registry) throws {
        guard !unreadable, next.slots.count <= 12, next.indexes.count <= 8 else { throw NativeError.message("插件仓库不可写或已达到容量上限。") }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtection])
        registry = next
        diagnosis = nil
    }
    func install(_ p: OfflinePlugin) throws {
        let id = p.manifest.id
        let old = registry.slots[id]
        if old != nil {
            guard let prior = installed[id], prior.signer == p.signer,
                  let a = SemanticVersion(prior.manifest.version), let b = SemanticVersion(p.manifest.version), a < b else {
                throw NativeError.message("版本未升高、签名者发生变化或原包已损坏。保留原版本。")
            }
        }
        var next = registry
        next.slots[id] = Slot(current: p.archive, previous: old?.current, enabled: old?.enabled ?? false, hash: p.hash, previousHash: old?.hash)
        try save(next)
        installed[id] = p
    }
    func toggle(_ id: String) throws {
        guard installed[id] != nil else { throw NativeError.message("请先恢复可用版本。") }
        var next = registry
        next.slots[id]?.enabled.toggle()
        try save(next)
    }
    func rollback(_ id: String) throws {
        guard let old = registry.slots[id]?.previous else { throw NativeError.message("没有上一版。") }
        let p = try OfflinePlugin(old)
        guard p.hash == registry.slots[id]?.previousHash, p.manifest.id == id else { throw NativeError.message("旧版本已损坏。") }
        var next = registry
        next.slots[id] = Slot(current: old, enabled: false, hash: p.hash)
        try save(next)
        installed[id] = p
    }
    func remove(_ id: String) throws {
        var next = registry
        next.slots[id] = nil
        try save(next)
        installed[id] = nil
    }
    static let community = "https://raw.githubusercontent.com/GJY1026/coda-plugins/main/index.json"
    static func parseIndex(_ data: Data) throws -> [PluginOffer] {
        struct Index: Decodable { let plugins: [PluginOffer] }
        guard data.count <= PluginTransfer.index.limit else { throw PluginTransfer.index.overflow }
        let decoder = JSONDecoder()
        guard let entries = (try? decoder.decode(Index.self, from: data).plugins) ?? (try? decoder.decode([PluginOffer].self, from: data)) else {
            throw NativeError.message("索引格式错误，请提供 JSON 插件列表，包含 id、name、version 和 url。")
        }
        guard entries.count <= 100, Set(entries.map(\.id)).count == entries.count,
              entries.allSatisfy({ !$0.id.isEmpty && $0.id.count <= 128 && !$0.name.isEmpty && $0.name.count <= 256 }) else {
            throw NativeError.message("索引超过 100 项、标识重复或名称无效。")
        }
        return entries
    }
    func index(_ address: String, remove: Bool = false) async throws {
        var key = address
        if !remove { key = try PluginTransfer.url(address).absoluteString }
        var list: [PluginOffer]?
        if !remove { list = try Self.parseIndex(await Self.download(key, kind: .index)) }
        try Task.checkCancellation()
        var next = registry
        next.indexes[key] = list
        try save(next)
    }
    static func download(_ address: String, kind: PluginTransfer = .package) async throws -> Data {
        let url = try PluginTransfer.url(address)
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 20
        let session = URLSession(configuration: config, delegate: PluginRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let fallback = kind.contentsRequest(for: url)
        do {
            return try await receive(URLRequest(url: url), in: session, kind: kind, allowRetry: fallback != nil)
        } catch {
            try Task.checkCancellation()
            let retryable = (error as? URLError).map { [.timedOut, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed].contains($0.code) } ?? false
            guard let fallback, retryable || error is TemporaryRawFailure else { throw error }
            return try await receive(fallback, in: session, kind: kind, allowRetry: false)
        }
    }

    private struct TemporaryRawFailure: Error {}
    private static func receive(_ request: URLRequest, in session: URLSession, kind: PluginTransfer, allowRetry: Bool) async throws -> Data {
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw NativeError.message("插件源未返回 HTTP 响应。") }
        if allowRetry && (500...599).contains(http.statusCode) { throw TemporaryRawFailure() }
        try kind.validate(http.statusCode, length: response.expectedContentLength)
        var data = Data()
        for try await byte in bytes {
            guard data.count < kind.limit else { throw kind.overflow }
            data.append(byte)
        }
        try Task.checkCancellation()
        guard !data.isEmpty else { throw NativeError.message("服务器返回了空文件。") }
        return data
    }
}

extension PluginOffer {
    var issue: String? {
        guard (try? PluginTransfer.url(url)) != nil else { return "下载地址不符合 HTTPS 要求" }
        guard SemanticVersion(version) != nil else { return "版本格式无效" }
        guard let sha256, sha256.utf8.count == 64, sha256.allSatisfy({ $0.isHexDigit }) else { return "索引缺少有效的 SHA-256" }
        return nil
    }
}

extension PluginCompatibility {
    static func failure(_ error: Error) -> (Self, String) {
        switch error {
        case PluginManifest.Problem.hostTooOld, PluginManifest.Problem.format: return (.needsHost, error.localizedDescription)
        case PluginManifest.Problem.unknownCapability, PluginManifest.Problem.unknownPermission, PluginArchive.Failure.unsupported:
            return (.unsupported, error.localizedDescription)
        case PluginArchive.Failure.tooLarge: return (.unsupported, "解包内容或文件超过 512 KB 安全限制")
        case is NativeError:
            let reason = error.localizedDescription
            return (reason.contains("离线") ? .unsupported : .broken, reason)
        default: return (.broken, "请检查 ZIP 结构、plugin.json、入口文件和包体完整性")
        }
    }
}
