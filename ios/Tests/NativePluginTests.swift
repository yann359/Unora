import XCTest
@testable import MusicDL

@MainActor final class NativePluginTests: XCTestCase {
    func testIndexProtocolLimitsAndCompatibility() async throws {
        let clean = try PluginTransfer.url(" \nhttps://raw.githubusercontent.com/GJY1026/coda-plugins/\r\nmain/index.json \n")
        XCTAssertEqual(clean.absoluteString, MusicPlugins.community)
        XCTAssertEqual(PluginTransfer.index.contentsRequest(for: clean)?.url?.host, "api.github.com")
        XCTAssertNil(PluginTransfer.package.contentsRequest(for: clean))
        XCTAssertNil(PluginTransfer.index.contentsRequest(for: try PluginTransfer.url("https://example.org/index.json")))
        let packageURL = try PluginTransfer.url("https://raw.githubusercontent.com/GJY1026/coda-plugins/main/plugins/netease.codaplugin")
        XCTAssertEqual(PluginTransfer.package.contentsRequest(for: packageURL)?.url?.lastPathComponent, "netease.codaplugin")
        for value in ["http://example.org/plugin", "https://user@example.org/plugin", "https://localhost/a", "https://127.0.0.1/a", "https://example.org/a?key=x"] {
            XCTAssertThrowsError(try PluginTransfer.url(value))
        }
        let entry = PluginOffer(id: "netease", name: "网易云", version: "1.2.3", url: "https://example.org/p", sha256: String(repeating: "b", count: 64))
        let bytes = try JSONEncoder().encode(["plugins": [entry]])
        let result = try MusicPlugins.parseIndex(bytes)
        XCTAssertEqual(result.map(\.id), ["netease"])
        XCTAssertNil(result.first?.issue)
        XCTAssertThrowsError(try MusicPlugins.parseIndex(JSONEncoder().encode([entry,entry])))
        XCTAssertThrowsError(try MusicPlugins.parseIndex(Data("<html>".utf8)))
        XCTAssertNoThrow(try PluginTransfer.index.validate(200, length: 530000))
        XCTAssertThrowsError(try PluginTransfer.package.validate(200, length: 530000))
        XCTAssertThrowsError(try PluginTransfer.index.validate(503, length: 25)) { error in
            XCTAssertTrue(error.localizedDescription.contains("HTTP 503"))
        }
        XCTAssertEqual(PluginCompatibility.failure(PluginManifest.Problem.hostTooOld(">=8")).0, .needsHost)
        XCTAssertEqual(PluginCompatibility.failure(PluginManifest.Problem.unknownCapability("auth@1")).0, .unsupported)
        XCTAssertEqual(PluginCompatibility.failure(PluginArchive.Failure.notZip).0, .broken)
    }

    func testCommunityIndexOnSimulator() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let plugins = MusicPlugins(file: file)
        do { try await plugins.index("  " + MusicPlugins.community + "\n") }
        catch is URLError { throw XCTSkip("Public GitHub endpoint unavailable from simulator") }
        catch let error as NativeError where error.localizedDescription.hasPrefix("HTTP ") {
            throw XCTSkip(error.localizedDescription)
        }
        let offers = try XCTUnwrap(MusicPlugins(file: file).registry.indexes[MusicPlugins.community])
        XCTAssertFalse(offers.isEmpty)
        XCTAssertTrue(plugins.enabled.isEmpty)
        if let candidate = offers.first(where: { $0.id == "netease" }) {
            XCTAssertNil(candidate.issue)
        }
        try await plugins.index(MusicPlugins.community, remove: true)
        XCTAssertTrue(plugins.registry.indexes.isEmpty)
    }

    func testRegistryOnlyInEnhancedAndNoAccountByEnabling() async throws {
        let client = NativeClient(transport: { _ in Data() })
        client.loadOfflinePreview()
        XCTAssertTrue(client.platformPlugins.isEmpty)
        client.switchService(.enhanced)
        XCTAssertEqual(client.platformPlugins.count, client.sources.count)
        let qq = try XCTUnwrap(client.platformPlugins.first { $0.id == "qq" })
        XCTAssertEqual(qq.login, .none)
        client.enable(qq.id, false)
        do { _ = try await qq.search("test", in: client); XCTFail("disabled") } catch {}
        client.enable(qq.id, true)
        XCTAssertTrue(client.cookies.isEmpty)
        client.platformProfiles["qq"] = MusicAccountSummary(connection: .unverified)
        client.switchService(.classic)
        XCTAssertTrue(client.platformProfiles.isEmpty)
        do { _ = try await qq.search("test", in: client); XCTFail("stale plugin") } catch {}
    }

    func testQRExpiryReissueAndCancellation() async {
        let now = Date()
        let attempt = QRLoginAttempt(source: "netease", key: "second", expires: now.addingTimeInterval(60), epoch: 2)
        func valid(_ key: String = "second", _ epoch: Int = 2, _ cancelled: Bool = false, _ offset: Double = 0) -> Bool {
            attempt.accepts(source: "netease", key: key, active: "second", epoch: epoch, now: now.addingTimeInterval(offset), cancelled: cancelled)
        }
        XCTAssertTrue(valid())
        XCTAssertFalse(valid("first"))
        XCTAssertFalse(valid("second", 2, true))
        XCTAssertFalse(valid("second", 2, false, 60))
        XCTAssertFalse(valid("second", 4))
    }

    func testAccountSlotsIsolatePlatformAndAccount() async throws {
        let id = UUID()
        let first = AccountSlot(id: id, label: "one", platform: "test-one")
        let second = AccountSlot(id: UUID(), label: "two", platform: "test-one")
        let third = AccountSlot(id: id, label: "one", platform: "test-two")
        XCTAssertNotEqual(first.legacy.account, second.legacy.account)
        XCTAssertNotEqual(first.legacy.account, third.legacy.account)
        XCTAssertNotEqual(first.legacy.service, first.spotify.service)
        XCTAssertNotEqual(AccountSlot.index(first.platform).account, AccountSlot.index(third.platform).account)
        defer { try? first.legacy.remove(); try? second.legacy.remove(); try? third.legacy.remove() }
        do { try first.legacy.write("fixture-A") }
        catch { throw XCTSkip("No keychain entitlement in this unsigned simulator test host") }
        try second.legacy.write("fixture-B")
        try third.legacy.write("fixture-C")
        XCTAssertEqual(try first.legacy.read(), "fixture-A")
        try first.legacy.remove()
        XCTAssertNil(try first.legacy.read())
        XCTAssertEqual(try second.legacy.read(), "fixture-B")
        XCTAssertEqual(try third.legacy.read(), "fixture-C")
    }
}
