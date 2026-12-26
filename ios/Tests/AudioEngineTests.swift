import XCTest
import AVFoundation
import UIKit
@testable import MusicDL

@MainActor
final class AudioEngineTests: XCTestCase {
    func testLateSourceReplacementCannotReplaceNewCurrentSongOrQueue() {
        let engine = AudioEngine()
        defer { engine.shutdown() }
        let queue = songs(2)
        engine.handle(PlaybackRequest(action: "queue", songs: queue, index: 1, loop: "none", order: "list"))
        var late = queue[0]; late.source = "alternate"
        engine.replaceCurrentSource(late, expectedKey: queue[0].key)
        XCTAssertEqual(engine.songs, queue); XCTAssertEqual(engine.currentSong, queue[1])
        XCTAssertFalse(engine.isPlaying)
    }

    func testElevenRapidSkipsOnlyStartTheFinalRecording() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let queue = songs(12)
        let engine = AudioEngine(files: AudioFiles { song, _ in
            if song.id != "11" { try? await Task.sleep(for: .seconds(1)) }
            return AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        var played: Set<Int> = []
        engine.stateDidChange = { state in
            if state["playing"] as? Bool == true, let index = state["index"] as? Int { played.insert(index) }
        }
        engine.handle(PlaybackRequest(action: "queue", songs: queue, index: 0, loop: "none", order: "list"))
        engine.play()
        await Task.yield()
        for _ in 0..<11 { engine.skip(1) }
        for _ in 0..<80 {
            if engine.isPlaying { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(engine.currentSong, queue.last)
        XCTAssertEqual(played, [11])
        XCTAssertTrue(engine.isPlaying)
    }

    func testPreparingStreamDoesNotDownloadAndPreservesLocalFile() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let stream = try XCTUnwrap(URL(string: "https://media.example.invalid/song.mp3"))
        let files = AudioFiles { song, fallback in
            AssetDescriptor(url: fallback ? url : stream, headers: [:], temporary: "", source: song.source, id: song.id)
        }
        let song = songs(1)[0]
        let remote = try await files.prepare(song)
        XCTAssertEqual(remote.url, stream)
        XCTAssertFalse(remote.url.isFileURL)
        let local = try await files.prepare(song, fallback: true)
        XCTAssertEqual(local.url, url)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testExplicitPlayRecoversFromBeganWithoutEndedAfterSuspension() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        engine.handle(PlaybackRequest(action: "queue", songs: songs(1), index: 0, loop: "one", order: "list"))
        for _ in 0..<100 {
            if engine.player.currentItem?.status == .readyToPlay { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        engine.pause()
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
            userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue,
                       AVAudioSessionInterruptionWasSuspendedKey: true])
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(engine.playbackState, .interrupted)
        // A foreground event alone must not autoplay a paused song.
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertFalse(engine.isPlaying)
        engine.play()
        for _ in 0..<100 {
            if engine.isPlaying { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(engine.isPlaying); XCTAssertEqual(engine.playbackState, .playing)
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
            userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue])
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(engine.showsPauseControl, "Late interruption end must preserve explicit play")
        engine.togglePlayback()
        XCTAssertFalse(engine.showsPauseControl)
        engine.togglePlayback()
        XCTAssertTrue(engine.showsPauseControl)
        engine.togglePlayback()
        XCTAssertFalse(engine.isPlaying); XCTAssertEqual(engine.player.rate, 0)
    }

    func testFailedToEndRefreshThenSecondAlternativeAndIgnoreStaleFailure() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, fallback in
            let source = fallback ? (song.failedRecordings.contains("qq:a") ? "kuwo" : "qq") : "netease"
            return AssetDescriptor(url: url, headers: [:], temporary: "", source: source, id: "a")
        })
        defer { engine.shutdown() }
        var track = songs(1)[0]; track.source = "netease"; track.id = "a"
        engine.handle(PlaybackRequest(action: "queue", songs: [track], index: 0, loop: "none", order: "list"))
        engine.play()
        for expected in ["netease", "netease", "qq", "kuwo"] {
            for _ in 0..<100 where engine.player.currentItem?.status != .readyToPlay {
                try await Task.sleep(for: .milliseconds(30))
            }
            XCTAssertEqual(engine.activeSource, expected)
            let item = try XCTUnwrap(engine.player.currentItem)
            if expected == "kuwo" { break }
            for _ in 0..<2 {
                NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: item,
                    userInfo: [AVPlayerItemFailedToPlayToEndTimeErrorKey: URLError(.networkConnectionLost)])
            }
            for _ in 0..<50 where engine.player.currentItem === item {
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertFalse(engine.player.currentItem === item)
        }
        XCTAssertNil(engine.playerFacingError)
        engine.pause()
        NotificationCenter.default.post(name: .AVPlayerItemPlaybackStalled, object: engine.player.currentItem)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(engine.showsPauseControl)
        XCTAssertEqual(engine.player.rate, 0)
    }

    func testBrokenPreloadIsRetriedOnlyAtBoundary() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            if song.id == "1" { throw URLError(.userAuthenticationRequired) }
            return AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        engine.handle(PlaybackRequest(action: "queue", songs: songs(), index: 0, loop: "none", order: "list"))
        engine.play()
        for _ in 0..<100 where !engine.isPlaying { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNil(engine.playerFacingError)
        for _ in 0..<120 where engine.playerFacingError == nil { try await Task.sleep(for: .milliseconds(40)) }
        XCTAssertEqual(engine.index, 1)
        XCTAssertNotNil(engine.playerFacingError)
        XCTAssertFalse(engine.showsPauseControl)
    }

    func testDisconnectAndReconnectionRespectUserPause() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        for paused in [false, true] {
            let engine = AudioEngine(files: AudioFiles { song, _ in
                AssetDescriptor(url: url, headers: [:], temporary: "", source: "qq", id: song.id)
            })
            defer { engine.shutdown() }
            engine.playSongs(songs(1))
            for _ in 0..<100 where !engine.isPlaying { try await Task.sleep(for: .milliseconds(25)) }
            engine.networkChanged(false)
            NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: engine.player.currentItem,
                userInfo: [AVPlayerItemFailedToPlayToEndTimeErrorKey: URLError(.notConnectedToInternet)])
            for _ in 0..<50 where engine.playerFacingError == nil { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertTrue(engine.playerFacingError?.contains("互联网") == true)
            if paused { engine.pause() }
            engine.networkChanged(true)
            for _ in 0..<100 where !paused && !engine.isPlaying { try await Task.sleep(for: .milliseconds(25)) }
            XCTAssertEqual(engine.showsPauseControl, !paused)
            XCTAssertEqual(engine.isPlaying, !paused)
        }
    }

    func testCDNExpiredThenInterruptedAndCappedSegmentsReachNaturalEnd() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file) }
        let server = try PlaybackFixture(audio: Data(contentsOf: file))
        defer { server.stop() }
        for _ in 0..<100 where server.url == nil { try await Task.sleep(for: .milliseconds(20)) }
        let root = try XCTUnwrap(server.url)
        actor Links {
            var count = 0
            func next() -> String { count += 1; return count == 1 ? "expired.wav" : "capped.wav" }
        }
        let links = Links()
        let engine = AudioEngine(files: AudioFiles { song, fallback in
            if fallback { throw PlaybackFault(.noMatch) }
            let name = await links.next()
            return AssetDescriptor(url: root.appendingPathComponent(name), headers: ["Referer": "https://example.invalid/"],
                                   temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        engine.rangeDelivered = { next in server.delivered(next) }
        var song = songs(1)[0]; song.source = "qq"
        engine.handle(PlaybackRequest(action: "queue", songs: [song], index: 0, loop: "none", order: "list"))
        engine.play()
        for _ in 0..<200 where !engine.isPlaying && engine.playerFacingError == nil { try await Task.sleep(for: .milliseconds(40)) }
        XCTAssertTrue(engine.isPlaying, engine.lastPlaybackDiagnostic ?? "no playback")
        for _ in 0..<100 where !server.resumed && engine.isPlaying {
            try await Task.sleep(for: .milliseconds(10))
        }
        engine.pause()
        engine.seek(0.4)
        for _ in 0..<100 {
            let actual = engine.player.currentTime().seconds
            if actual.isFinite && abs(actual - 0.4) <= 0.1 { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertEqual(engine.player.currentTime().seconds, 0.4, accuracy: 0.1)
        engine.play()
        var furthest = 0.0
        for _ in 0..<200 where engine.showsPauseControl {
            furthest = max(furthest,engine.player.currentTime().seconds)
            try await Task.sleep(for: .milliseconds(35))
        }
        XCTAssertGreaterThan(furthest, 1.2)
        XCTAssertFalse(engine.showsPauseControl)
        XCTAssertNil(engine.playerFacingError)
        let resolutions = await links.count
        XCTAssertEqual(resolutions, 2)
        XCTAssertTrue(server.resumed, server.history)
        XCTAssertFalse(engine.lastPlaybackDiagnostic?.contains("http://") == true)
    }

    func testExhaustedSourcesStopUntilExplicitReplay() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file) }
        actor Control {
            var calls = 0
            func next() -> Bool { calls += 1; return calls > 2 }
        }
        let probe = Control()
        let engine = AudioEngine(files: AudioFiles { song, fallback in
            if await probe.next() {
                return AssetDescriptor(url: file, headers: [:], temporary: "", source: song.source, id: song.id)
            }
            throw PlaybackFault(fallback ? .noMatch : .permission)
        })
        defer { engine.shutdown() }
        let queue = songs(1)
        engine.handle(PlaybackRequest(action: "queue", songs: queue, index: 0, loop: "none", order: "list"))
        engine.play()
        for _ in 0..<80 where engine.playerFacingError == nil { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertEqual(engine.playerFacingError, PlaybackFault.Kind.permission.message)
        XCTAssertFalse(engine.showsPauseControl)
        let count = await probe.calls
        XCTAssertEqual(count, 2)
        engine.play()
        for _ in 0..<100 where !engine.isPlaying { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNil(engine.playerFacingError)
    }

    func testSingleOriginOfflineErrorWhilePathIsOnlineUsesAlternative() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file) }
        let engine = AudioEngine(files: AudioFiles { song, fallback in
            guard fallback else { throw URLError(.notConnectedToInternet) }
            return AssetDescriptor(url: file, headers: [:], temporary: "", source: "kuwo", id: "verified")
        })
        defer { engine.shutdown() }
        engine.networkChanged(true)
        engine.playSongs(songs(1))
        for _ in 0..<100 where !engine.isPlaying { try await Task.sleep(for: .milliseconds(30)) }
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNil(engine.playerFacingError)
        XCTAssertEqual(engine.activeSource, "kuwo")
    }

    private func fixture() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 72000)!
        buffer.frameLength = 72000
        for n in 0..<72000 { buffer.floatChannelData![0][n] = Float(sin(Double(n) * 440 * 2 * .pi / 48000)) * 0.02 }
        try file.write(from: buffer)
        return url
    }

    private func songs(_ count: Int = 3) -> [Song] {
        (0..<count).map { Song(id: "\($0)", source: "fixture", name: "Fixture \($0)",
                             artist: "CI", album: "Native queue", cover: "", duration: 2, extra: "") }
    }

    func testThreeTracksAdvanceWithoutJavaScriptOrHTTP() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let files = AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        }
        let engine = AudioEngine(files: files)
        defer { engine.shutdown() }
        let completed = expectation(description: "all three native tracks played")
        var played = Set<Int>()
        engine.stateDidChange = { state in
            if state["playing"] as? Bool == true, let index = state["index"] as? Int {
                played.insert(index)
                if played == [0, 1, 2] { completed.fulfill(); engine.stateDidChange = nil }
            }
        }
        engine.handle(PlaybackRequest(action: "queue", songs: songs(), index: 0, loop: "none", order: "list"))
        engine.play()
        await fulfillment(of: [completed], timeout: 20)
        XCTAssertEqual(played, [0, 1, 2])
    }

    func testUserPauseDuringInterruptionDoesNotResume() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        engine.handle(PlaybackRequest(action: "queue", songs: songs(1), index: 0, loop: "one", order: "list"))
        engine.play()
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
            userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        try await Task.sleep(nanoseconds: 100_000_000)
        engine.pause()
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
            userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue,
                       AVAudioSessionInterruptionOptionKey: AVAudioSession.InterruptionOptions.shouldResume.rawValue])
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(engine.player.rate, 0)
    }

    func testRemovingHeadphoneRoutePauses() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        let started = expectation(description: "audible player started before route removal")
        engine.stateDidChange = { state in
            if state["playing"] as? Bool == true { started.fulfill(); engine.stateDidChange = nil }
        }
        engine.handle(PlaybackRequest(action: "queue", songs: songs(1), index: 0, loop: "one", order: "list"))
        engine.play()
        await fulfillment(of: [started], timeout: 10)
        NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: nil,
            userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(engine.player.rate, 0)
    }

    func testReplacingQueueDiscardsStalePreparation() async throws {
        let oldURL = try fixture()
        let newURL = try fixture()
        defer { try? FileManager.default.removeItem(at: oldURL); try? FileManager.default.removeItem(at: newURL) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            if song.id == "old" { try await Task.sleep(nanoseconds: 250_000_000) }
            return AssetDescriptor(url: song.id == "old" ? oldURL : newURL, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        var old = songs(1)[0]; old.id = "old"
        var new = songs(1)[0]; new.id = "new"
        engine.handle(PlaybackRequest(action: "queue", songs: [old], index: 0, loop: "one", order: "list"))
        engine.play()
        try await Task.sleep(nanoseconds: 30_000_000)
        engine.handle(PlaybackRequest(action: "queue", songs: [new], index: 0, loop: "one", order: "list"))
        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertFalse(engine.player.items().isEmpty)
        for item in engine.player.items() { XCTAssertEqual((item.asset as? AVURLAsset)?.url, newURL) }
    }

    func testMediaServiceResetPreservesExplicitPause() async throws {
        let engine = AudioEngine()
        defer { engine.shutdown() }
        let previousPlayer = engine.player
        engine.pause()
        NotificationCenter.default.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertFalse(engine.player === previousPlayer)
        XCTAssertEqual(engine.player.rate, 0)
    }

    func testSwitchModesWhilePlayingKeepsItemAndQueue() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        let model = AppModel(audio: engine)
        model.client.loadOfflinePreview()
        let list = songs()
        engine.playSongs(list)
        for _ in 0..<80 where !engine.isPlaying { try await Task.sleep(for: .milliseconds(50)) }
        let item = try XCTUnwrap(engine.player.currentItem)
        XCTAssertTrue(engine.isPlaying)
        for _ in 0..<10 {
            model.client.switchService(.enhanced)
            model.client.switchService(.classic)
        }
        XCTAssertTrue(engine.player.currentItem === item)
        XCTAssertEqual(engine.songs, list)
        XCTAssertTrue(engine.showsPauseControl)
        engine.pause()
        model.client.switchService(.enhanced)
        XCTAssertFalse(engine.showsPauseControl)
        XCTAssertTrue(engine.player.currentItem === item)
    }

    func testManualSourceReplacementPreservesQueueAndPausedPosition() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let engine = AudioEngine(files: AudioFiles { song, _ in
            AssetDescriptor(url: url, headers: [:], temporary: "", source: song.source, id: song.id)
        })
        defer { engine.shutdown() }
        let original = songs()
        engine.handle(PlaybackRequest(action: "queue", songs: original, index: 0, loop: "all", order: "list"))
        for _ in 0..<100 {
            if engine.player.currentItem?.status == .readyToPlay { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(engine.player.currentItem?.status, .readyToPlay)
        engine.seek(0.5)
        for _ in 0..<100 {
            if abs(engine.player.currentTime().seconds - 0.5) < 0.1 { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(engine.player.currentTime().seconds, 0.5, accuracy: 0.1)
        var replacement = original[0]; replacement.source = "alternate"; replacement.id = "replacement"
        engine.replaceCurrentSource(replacement, expectedKey: original[0].key)
        for _ in 0..<100 {
            if engine.player.currentItem?.status == .readyToPlay,
               abs(engine.player.currentTime().seconds - 0.5) < 0.1 { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(engine.songs.count, 3)
        XCTAssertEqual(engine.songs[1], original[1])
        XCTAssertEqual(engine.songs[2], original[2])
        XCTAssertEqual(engine.currentSong?.source, "alternate")
        XCTAssertEqual(engine.player.rate, 0)
        XCTAssertEqual(engine.player.currentTime().seconds, 0.5, accuracy: 0.1)
    }
}
