import Foundation
import JavaScriptCore
import CryptoKit

extension Data {
    var packageHash: String { SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined() }
}

/// The only executable entry accepted in this beta. Package authors supply
/// JSON records. Never interpolate those records into the compiled program.
struct OfflinePlugin {
    static let entry = """
    module.exports.activate = function(coda) {
      coda.sources.register({id: sourceID, capabilities: {
        'search@1': {searchSongs: (q,limit,offset) => {
          const rows = catalog.filter(x => (x.title+' '+x.artist+' '+x.alias).toLowerCase().includes(q.toLowerCase()));
          const items = rows.slice(offset,offset+limit).map(x => ({id:x.id, title:x.title, artists:[{name:x.artist}], album:{name:x.album}, durationMs:x.durationMs}));
          return {items, total:rows.length, hasMore:offset+limit<rows.length};
        }},
        'lyrics@1': {getLyrics: song => ({lrc:catalog.find(x => x.id === song.id)?.lyrics || ''})},
        'playback.audio@1': {qualities:['standard'], getAudioSource: song => ({url:'unora-local://track/'+song.id, quality:'standard'})}
      }});
    };
    """
    struct Track: Codable {
        let id, title, artist, album, alias, lyrics: String
        let durationMs: Int
        func sameMetadata(_ song: Song) -> Bool {
            title == song.name && artist == song.artist && !album.isEmpty && album == song.album
        }
        func matches(_ song: Song) -> Bool {
            sameMetadata(song) && durationMs > 0 && song.duration > 0 && abs(Double(durationMs) / 1000 - Double(song.duration)) <= 1
        }
    }
    let manifest: PluginManifest
    let records: [Track]
    let hash: String
    let signer: String?
    let archive: Data
    var sourceID: String { "plugin." + manifest.id }

    init(_ archive: Data, expected: PluginOffer? = nil) throws {
        guard !archive.isEmpty, archive.count <= PluginArchive.sizeLimit else { throw PluginArchive.Failure.tooLarge }
        let hash = archive.packageHash
        if let expected, expected.sha256?.lowercased() != hash { throw NativeError.message("索引缺少 SHA-256 或包体校验失败。") }
        var files: [String: Data] = [:]
        var total = 0
        let entries = try PluginArchive.centralDirectory(archive)
        if entries.contains(where: { $0.size > PluginArchive.sizeLimit }) { throw PluginArchive.Failure.tooLarge }
        let root = entries.contains { $0.name == "plugin.json" }
        var folder: String?
        for entry in entries {
            let path = entry.name.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard path.count == (root ? 1 : 2), path.allSatisfy({ !$0.hasPrefix(".") && !$0.contains("\\") }),
                  let key = path.last, files[key] == nil, entry.size <= PluginArchive.sizeLimit else {
                throw NativeError.message("插件目录结构不安全。")
            }
            if !root {
                guard !path[0].isEmpty, folder == nil || folder == path[0] else { throw PluginArchive.Failure.notZip }
                folder = path[0]
                if key.isEmpty { continue }
            }
            total += entry.size
            guard total <= PluginArchive.sizeLimit else { throw PluginArchive.Failure.tooLarge }
            files[key] = try PluginArchive.contents(of: entry, in: archive)
        }
        let decoder = JSONDecoder()
        let m = try decoder.decode(PluginManifest.self, from: files["plugin.json"] ?? Data())
        try m.validate(hostVersion: "0.1.7")
        if let expected, m.id != expected.id || m.version != expected.version { throw NativeError.message("索引与插件身份不符。") }
        guard m.sources.count == 1, m.permissions?.isEmpty != false, m.hosts?.isEmpty != false,
              m.secrets?.isEmpty != false, m.legacy == nil,
              Set(m.sources[0].requires) == Set(["search@1","lyrics@1","playback.audio@1"]),
              Set(files.keys).isSubset(of: ["plugin.json", m.main, PluginArchive.signatureFile]),
              let script = files[m.main].flatMap({ String(data: $0, encoding: .utf8) }) else {
            throw NativeError.message("仅兼容单来源离线目录。暂不开放网络、文件、登录或密钥权限。")
        }
        let prefix = "const sourceID = \"\(m.sources[0].id)\";\nconst catalog = "
        let suffix = ";\n" + Self.entry
        guard script.hasPrefix(prefix), script.hasSuffix(suffix) else { throw NativeError.message("未通过离线入口检查，不执行未知脚本。") }
        let json = String(script.dropFirst(prefix.count).dropLast(suffix.count))
        let records = try decoder.decode([Track].self, from: Data(json.utf8))
        guard (1...100).contains(records.count), Set(records.map(\.id)).count == records.count,
              records.allSatisfy({ !$0.title.isEmpty && !$0.artist.isEmpty && !$0.album.isEmpty && PluginManifest.isValidID($0.id) && (1...86400000).contains($0.durationMs) }) else {
            throw NativeError.message("曲目数据无效。")
        }
        if let signature = files.removeValue(forKey: PluginArchive.signatureFile) {
            let sig = try decoder.decode(PluginArchive.Signature.self, from: signature)
            let digest = files.map { $0.key + "\u{0}" + $0.value.packageHash }.sorted().joined(separator: "\n")
            guard sig.verifies(digest: Data(digest.utf8).packageHash) else { throw NativeError.message("作者签名无效。") }
            signer = sig.publicKey
        } else { signer = nil }
        self.hash = hash; self.manifest = m; self.archive = archive; self.records = records
    }

    private static let worker = DispatchQueue(label: "unora.offline-plugin", qos: .userInitiated)
    func invoke(_ operation: String, _ value: String, timeout: TimeInterval = 1) async throws -> Data {
        try Task.checkCancellation()
        let result: Data = try await withCheckedThrowingContinuation { continuation in
            let gate = PluginDeadline(continuation)
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { gate.finish(.failure(NativeError.message("插件执行超时。"))) }
            Self.worker.async {
                guard timeout > 0, !gate.expired else { return }
                autoreleasepool {
                    do {
                        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else { throw MusicAccountError.service }
                        let json = String(decoding: try JSONEncoder().encode(records), as: UTF8.self)
                        context.setObject(json, forKeyedSubscript: "raw" as NSString)
                        context.setObject(String(value.prefix(256)), forKeyedSubscript: "input" as NSString)
                        context.setObject(operation, forKeyedSubscript: "op" as NSString)
                        context.setObject(manifest.sources[0].id, forKeyedSubscript: "sourceID" as NSString)
                        let code = """
                        const catalog = JSON.parse(raw), module = {exports:{}};
                        let caps;
                        \(Self.entry)
                        module.exports.activate({sources:{register:s=>{if(s.id===sourceID)caps=s.capabilities;}}});
                        JSON.stringify(op==='search' ? caps['search@1'].searchSongs(input,100,0).items.map(x=>x.id)
                          : op==='lyrics' ? caps['lyrics@1'].getLyrics({id:input}).lrc
                          : caps['playback.audio@1'].getAudioSource({id:input}).url);
                        """
                        guard let str = context.evaluateScript(code)?.toString(), context.exception == nil else { throw MusicAccountError.service }
                        gate.finish(.success(Data(str.utf8)))
                    } catch { gate.finish(.failure(NativeError.message("离线插件执行失败。"))) }
                }
            }
        }
        try Task.checkCancellation()
        return result
    }
}

private final class PluginDeadline: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: CheckedContinuation<Data, Error>?
    init(_ value: CheckedContinuation<Data, Error>) { pending = value }
    var expired: Bool { lock.lock(); defer { lock.unlock() }; return pending == nil }
    func finish(_ value: Result<Data, Error>) {
        lock.lock()
        let callback = pending
        pending = nil
        lock.unlock()
        callback?.resume(with: value)
    }
}
