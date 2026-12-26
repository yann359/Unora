import Foundation
import CryptoKit

struct Song: Codable, Equatable {
    var id: String
    var source: String
    var name: String
    var artist: String
    var album: String
    var cover: String
    var duration: Int
    var extra: String
    var albumID: String? = nil
    var link: String? = nil
    var isVIP: Bool? = nil
    var bitrate: Int? = nil
    // Search mappings are session-only. Library, favorites and queue snapshots keep their original schema.
    var alternatives: [Song] = []
    // Request-only fields. Never serialized with a library or queue snapshot.
    var failedRecordings: Set<String> = []
    var allowedSources: [String]? = nil
    private enum CodingKeys: String, CodingKey {
        case id, source, name, artist, album, cover, duration, extra, link, bitrate
        case albumID = "album_id", isVIP = "is_vip"
    }
    var key: String { source + ":" + id + ":" + extra }
    var officialPlaybackURL: URL? {
        let host: String
        switch source {
        case "apple": host = "music.apple.com"
        case "spotify": host = "open.spotify.com"
        default: return nil
        }
        if let link, let url = URL(string: link), url.scheme == "https", url.host?.lowercased() == host,
           url.user == nil, url.password == nil, url.port == nil { return url }
        if source == "spotify", id.count == 22, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) {
            return URL(string: "https://open.spotify.com/track/" + id)
        }
        if source == "apple", !id.isEmpty, id.allSatisfy({ $0.isASCII && $0.isNumber }) {
            return URL(string: "https://music.apple.com/song/" + id)
        }
        return nil
    }
    var sourceAvailable: Bool { ["netease", "apple", "qq", "soda", "kugou", "spotify", "kuwo", "migu", "fivesing", "jamendo", "joox", "qianqian", "bilibili", "local", "local-file"].contains(source) }
    var canRequestDownload: Bool { sourceAvailable && !["apple", "spotify", "soda", "migu"].contains(source) }
}

struct PlaybackRequest: Decodable {
    var action: String
    var songs: [Song]?
    var index: Int?
    var loop: String?
    var order: String?
    var value: Double?
}

struct AssetDescriptor: Decodable {
    var url: URL
    var headers: [String: String]
    var temporary: String
    var source: String
    var id: String
    var song: Song? = nil
}

enum NativeError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}

enum GoBridge {
    // Go may perform network I/O. Never call it on the UI/audio thread.
    private static let worker = DispatchQueue(label: "musicdl.resolver", qos: .userInitiated)
    private static let audioWorkers: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "unora.playback-resolution"
        queue.qualityOfService = .userInitiated
        queue.maxConcurrentOperationCount = 2
        return queue
    }()

    private struct RankRequest: Encodable {
        struct Params: Encodable {
            let q: String
            let songs: [Song]
            let latency: [String: Int]
        }
        let action = "search.rank"
        let params: Params
    }

    static func rankedSongs(_ songs: [Song], query: String, latency: [String: Int]) async throws -> [Song] {
        guard songs.count > 1 else { return songs }
        try Task.checkCancellation()
        let request = RankRequest(params: .init(q: query, songs: songs, latency: latency))
        let input = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
        let response = try await call { input.withCString { MusicDLRequest(UnsafeMutablePointer(mutating: $0)) } }
        try Task.checkCancellation()
        struct Groups: Decodable { let data: [[Int]] }
        let groups = try JSONDecoder().decode(Groups.self, from: response).data
        guard groups.allSatisfy({ !$0.isEmpty }), groups.flatMap({ $0 }).sorted() == Array(songs.indices) else {
            throw NativeError.message("搜索结果暂时无法整理")
        }
        return groups.map { indices in
            var song = songs[indices[0]]
            song.alternatives = indices.dropFirst().map { songs[$0] }
            return song
        }
    }

    static func start(root: String) async throws -> URL {
        let data = try await call { root.withCString { MusicDLStart(UnsafeMutablePointer(mutating: $0)) } }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: String],
              let value = object["url"], let url = URL(string: value) else {
            throw NativeError.message("本地功能服务启动失败")
        }
        // A locked Keychain must not prevent startup or public search.
        _ = try? await accountSessions()
        return url
    }

    // Serialize Keychain writes and native memory updates off the main thread.
    // Only opaque change fingerprints are published to SwiftUI.
    static func accountSessions(changes: [String: String] = [:]) async throws -> [String: String] {
        try await withCheckedThrowingContinuation { continuation in
            worker.async {
                do {
                    let vault = DeviceKeychain<[String: String]>(service: "com.guohuiyuan.musicdl.accounts", account: "provider-sessions")
                    func invoke(_ action: String, _ values: [String: String] = [:]) throws -> Data {
                        let data = try JSONSerialization.data(withJSONObject: ["action": action, "params": ["cookies": values]] as [String: Any])
                        return try String(decoding: data, as: UTF8.self).withCString {
                            try decodeResponse(MusicDLRequest(UnsafeMutablePointer(mutating: $0)))
                        }
                    }
                    struct Response: Decodable { let data: [String: String] }
                    let active = try JSONDecoder().decode(Response.self, from: invoke("cookies.get")).data
                    let saved = try vault.read()
                    var sessions = saved ?? active
                    if saved == nil && !active.isEmpty {
                        try vault.write(active)
                        guard try vault.read() == active else { throw MusicAccountError.storage }
                        _ = try invoke("cookies.migrate", active)
                    }
                    if !changes.isEmpty {
                        for (source, value) in changes {
                            sessions[source] = value.isEmpty ? nil : value
                        }
                        try vault.write(sessions)
                        guard try vault.read() == sessions else { throw MusicAccountError.storage }
                    }
                    if active != sessions {
                        let patch = active.mapValues { _ in "" }.merging(sessions) { _, new in new }
                        _ = try invoke("cookies.save", patch)
                    }
                    continuation.resume(returning: sessions.mapValues { Data(SHA256.hash(data: Data($0.utf8))).base64EncodedString() })
                } catch { continuation.resume(throwing: MusicAccountError.storage) }
            }
        }
    }

    static func resolve(_ song: Song, fallback: Bool) async throws -> AssetDescriptor {
        if !fallback && song.source == "spotify" { try await MusicAccounts.shared.prepareSpotifySession() }
        var data = try JSONEncoder().encode(song)
        let includeAlternatives = fallback || (["apple", "spotify"].contains(song.source) && !song.alternatives.isEmpty)
        if song.allowedSources != nil || includeAlternatives {
            var object = try JSONDecoder().decode([String: JSONValue].self, from: data)
            if let allowed = song.allowedSources { object["allowed_sources"] = try .encoded(allowed) }
            if includeAlternatives {
                object["failed_recordings"] = try .encoded(song.failedRecordings.sorted())
                object["alternatives"] = try .encoded(Array(song.alternatives.prefix(12)))
            }
            data = try JSONEncoder().encode(object)
        }
        let encoded = String(decoding: data, as: UTF8.self)
        do { return try await resolveRequest(encoded, fallback: fallback) }
        catch {
            guard !fallback, song.source == "spotify", (error as? PlaybackFault)?.kind == .authorization else { throw error }
            try await MusicAccounts.shared.prepareSpotifySession(force: true)
            do { return try await resolveRequest(encoded, fallback: fallback) }
            catch {
                if (error as? PlaybackFault)?.kind == .authorization {
                    await MusicAccounts.shared.expireSpotify()
                    throw MusicAccountError.expired
                }
                throw error
            }
        }
    }
    private static func resolveRequest(_ encoded: String, fallback: Bool) async throws -> AssetDescriptor {
        try Task.checkCancellation()
        let id = UUID().uuidString
        id.withCString { MusicDLBeginResolve(UnsafeMutablePointer(mutating: $0)) }
        return try await withTaskCancellationHandler {
            let data: Data = try await withCheckedThrowingContinuation { continuation in
                audioWorkers.addOperation {
                    let pointer = id.withCString { idPointer in
                        encoded.withCString { MusicDLResolveRequest(UnsafeMutablePointer(mutating: idPointer), UnsafeMutablePointer(mutating: $0), fallback ? 1 : 0) }
                    }
                    do { continuation.resume(returning: try decodeResponse(pointer)) }
                    catch { continuation.resume(throwing: error) }
                }
            }
            try Task.checkCancellation()
            struct Failure: Decodable { let playback_error: String }
            if let issue = try? JSONDecoder().decode(Failure.self, from: data) {
                if issue.playback_error == "cancelled" { throw CancellationError() }
                throw PlaybackFault(PlaybackFault.Kind(rawValue: issue.playback_error) ?? .resolution)
            }
            return try JSONDecoder().decode(AssetDescriptor.self, from: data)
        } onCancel: {
            id.withCString { MusicDLCancelResolve(UnsafeMutablePointer(mutating: $0)) }
        }
    }

    static func installSpotifySession(accessToken: String, expires: Date) async throws {
        let payload: [String: Any] = ["action": "auth.spotify.session", "params": ["access_token": accessToken, "expires_at": Int(expires.timeIntervalSince1970)]]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let text = String(decoding: data, as: UTF8.self)
        _ = try await call { text.withCString { MusicDLRequest(UnsafeMutablePointer(mutating: $0)) } }
    }

    private static func call(_ operation: @escaping () -> UnsafeMutablePointer<CChar>?) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            worker.async {
                do { continuation.resume(returning: try decodeResponse(operation())) }
                catch { continuation.resume(throwing: error) }
            }
        }
    }

    private static func decodeResponse(_ pointer: UnsafeMutablePointer<CChar>?) throws -> Data {
        guard let pointer else { throw NativeError.message("音乐服务未返回结果") }
        let data = Data(String(cString: pointer).utf8)
        MusicDLFree(pointer)
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: String],
           let error = object["error"] { throw NativeError.message(error) }
        return data
    }
}

actor AudioFiles {
    struct Prepared {
        let url: URL
        let source: String
        let song: Song?
        let userAgent: String?
        let referer: String?
        var id: String = ""
    }

    private let resolver: (Song, Bool) async throws -> AssetDescriptor

    init(resolver: @escaping (Song, Bool) async throws -> AssetDescriptor = { song, fallback in
        try await GoBridge.resolve(song, fallback: fallback)
    }) {
        self.resolver = resolver
        let previousCache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NativeAudio", isDirectory: true)
        // One-time compatibility with the old cache. Only this app's UUID
        // files are removed; the library and user downloads have other roots.
        Task.detached(priority: .utility) {
            let files = try? FileManager.default.contentsOfDirectory(at: previousCache, includingPropertiesForKeys: [.isRegularFileKey])
            for file in files ?? [] where UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil {
                if (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                    try? FileManager.default.removeItem(at: file)
                }
            }
        }
    }

    func prepare(_ song: Song, fallback: Bool = false) async throws -> Prepared {
        try Task.checkCancellation()
        let descriptor = try await resolver(song, fallback)
        try Task.checkCancellation()
        let url = descriptor.url
        let isLocal = url.isFileURL && descriptor.temporary.isEmpty
        let isRemote = ["https", "http"].contains(url.scheme ?? "") && url.host != nil &&
            url.user == nil && url.password == nil
        guard isLocal || isRemote else { throw NativeError.message("音源暂未返回可用地址") }
        return Prepared(url: url, source: descriptor.source, song: descriptor.song,
                        userAgent: descriptor.headers["User-Agent"], referer: descriptor.headers["Referer"], id: descriptor.id)
    }
}
