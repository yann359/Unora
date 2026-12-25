import Foundation
import Combine

struct PluginOffer: Codable {
    let id, name, version, url: String
    let sha256: String?
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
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
    func index(_ address: String, remove: Bool = false) async throws {
        struct Index: Decodable { let plugins: [PluginOffer] }
        var list: [PluginOffer]?
        if !remove {
            let data = try await Self.download(address)
            let entries = try JSONDecoder().decode(Index.self, from: data).plugins
            guard entries.count <= 100, Set(entries.map(\.id)).count == entries.count else { throw NativeError.message("索引条目过多或重复。") }
            list = entries
        }
        var next = registry
        next.indexes[address] = list
        try save(next)
    }
    static func download(_ address: String) async throws -> Data {
        guard let url = URL(string: address), url.scheme == "https", let host = url.host, host.contains("."),
              url.user == nil, url.password == nil, url.port == nil, url.query == nil, url.fragment == nil,
              !host.hasSuffix(".local"), host.last?.isLetter == true else { throw NativeError.message("请使用不含账号或参数的 HTTPS 直链。") }
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil; config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 15
        let session = URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.expectedContentLength <= PluginArchive.sizeLimit else {
            throw NativeError.message("下载失败，请检查直链和文件大小。")
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < PluginArchive.sizeLimit else { throw PluginArchive.Failure.tooLarge }
            data.append(byte)
        }
        return data
    }
}
