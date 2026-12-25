import XCTest
@testable import MusicDL

@MainActor final class ServiceUpgradeTests: XCTestCase {
    func testSwitchPersistenceAndNonDestructiveRecovery() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = NativeClient(preferences: defaults, transport: { _ in Data() })
        XCTAssertEqual(client.mode, .classic)
        client.switchService(.enhanced)
        XCTAssertEqual(client.mode, .classic)
        client.loadOfflinePreview()
        let library = client.collections
        let local = client.localSongs
        for _ in 0..<24 { client.switchService(.enhanced); client.switchService(.classic) }
        client.switchService(.enhanced)
        client.enable("qq", false)
        XCTAssertFalse(client.searchSources.contains { $0.id == "qq" })
        let restored = NativeClient(preferences: defaults, transport: { _ in Data() })
        XCTAssertEqual(restored.mode, .enhanced)
        XCTAssertFalse(restored.provider.permits("qq"))
        client.switchService(.classic)
        XCTAssertEqual(client.collections, library)
        XCTAssertEqual(client.localSongs, local)
        XCTAssertTrue(client.provider.permits("qq"))
    }

    func testMixedRunRangesAndVersionGuard() async throws {
        let line = try XCTUnwrap(LyricLine.parse("[00:00.00]<00:00.00>风🌙<00:02.00> Aかな한<00:09.00>").first)
        XCTAssertEqual(line.segmentRanges.first, NSRange(location: 0, length: 3))
        XCTAssertEqual(line.segments.first?.progress(at: 1), 0.5)
        let song = Song(id: "1", source: "local", name: "灯", artist: "甲", album: "一", cover: "", duration: 200, extra: "")
        var edit = song
        edit.name += " (Live)"
        XCTAssertFalse(LyricChoice.matches(song, edit))
        XCTAssertNotEqual(LyricChoice.version(song), LyricChoice.version(edit))
        XCTAssertFalse(LyricTimeline(LyricLine.parse("[00:02]普通行")).hasWordTimings)
    }

    func testPluginLifecycleIntegrityAndBudget() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let manager = MusicPlugins(file: file)
        func package(_ version: String) throws -> OfflinePlugin {
            let path = try XCTUnwrap(Bundle(for: ServiceUpgradeTests.self).resourceURL)
                .appendingPathComponent("Examples/catalog-" + version + ".codaplugin")
            return try OfflinePlugin(Data(contentsOf: path))
        }
        let p = try package("1")
        try manager.install(p)
        XCTAssertTrue(manager.enabled.isEmpty)
        try manager.toggle(p.manifest.id)
        let client = NativeClient(transport: { input in
            let request = try JSONDecoder().decode(JSONValue.self, from: input)
            let key = request["action"].stringValue
            let body: String
            switch key {
            case "sources": body = #"{"sources":[{"id":"qq","search":true}]}"#
            case "collections.list": body = "[]"
            case "local.list": body = #"{"tracks":[{"name":"测试雨声","artist":"Unora","album":"测试","source":"local","id":"verified","duration":8},{"name":"测试雨声","artist":"Unora","album":"测试","source":"local","id":"other","duration":180}]}"#
            default: body = "{}"
            }
            return Data("{\"data\":\(body)}".utf8)
        })
        try await client.loadBootstrap()
        client.plugins = manager
        client.switchService(.enhanced)
        let found = try await client.search(query: "rain", sources: [p.sourceID])
        XCTAssertEqual(found.songs.map(\.id), ["verified"])
        let ids = try await p.invoke("search", "rain")
        XCTAssertEqual(try JSONDecoder().decode([String].self, from: ids), ["test"])
        let lyric = try await p.invoke("lyrics", "test")
        XCTAssertTrue(try JSONDecoder().decode(String.self, from: lyric).contains("<00:02.00>"))
        let playback = try await p.invoke("playback", "test")
        XCTAssertEqual(try JSONDecoder().decode(String.self, from: playback), "unora-local://track/test")
        do { _ = try await p.invoke("search", "", timeout: 0); XCTFail("expected timeout") } catch {}
        XCTAssertThrowsError(try OfflinePlugin(Data(p.archive.dropLast(24))))
        XCTAssertThrowsError(try manager.install(p))
        XCTAssertEqual(manager.enabled.first?.hash, p.hash)
        try manager.install(package("2"))
        try manager.rollback(p.manifest.id)
        XCTAssertEqual(MusicPlugins(file: file).installed[p.manifest.id]?.hash, p.hash)
        XCTAssertTrue(manager.enabled.isEmpty)
        try manager.remove(p.manifest.id)
        XCTAssertTrue(manager.installed.isEmpty)
    }
}
