import AVFoundation
import Combine
import MediaPlayer
import UIKit
import SwiftUI

/// The only playback owner. No WebView, JavaScript timer, or HTTP loopback
/// connection is used by the queue, remote controls, or interruption recovery.
@MainActor
final class AudioEngine: NSObject, ObservableObject, MPNowPlayingSessionDelegate {
    enum PlaybackState: String { case idle, preparing, ready, playing, paused, buffering, interrupted, recovering, error }
    @Published private(set) var playbackState: PlaybackState = .idle
    private var playbackError: String?
    // Each queue occurrence owns its budget, including a repeat of the same ID.
    private final class Attempt {
        var refreshed = false
        var excluded = Set<String>()
        var rejected = Set<URL>()
        var useFallback = false
        var switches = 0
        var cause: PlaybackFault?
        var recording = ""
        var address: URL?
        var resumed = false
        var trace: [String] = []
    }
    #if DEBUG
    var rangeDelivered: (@Sendable (Int64) -> Void)?
    #endif
    private var attempts: [ObjectIdentifier: Attempt] = [:]
    private var pendingNext: Int?
    private var online = true
    private var awaitingNetwork = false
    private var recovering = false
    @Published private(set) var lastPlaybackDiagnostic: String?
    private var recoveryWatchdog: Task<Void, Never>?
    private var savedPosition: Double = 0
    private(set) var player = AVQueuePlayer()
    @Published private(set) var message = "原生播放器就绪"
    var stateDidChange: (([String: Any]) -> Void)?
    private let files: AudioFiles
    @Published private(set) var songs: [Song] = []
    @Published private(set) var index = 0
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var lyricsSong: Song?
    @Published private(set) var isPlaying = false
    @Published private(set) var waiting = false
    var currentSong: Song? { songs.indices.contains(index) ? songs[index] : nil }
    var playerFacingError: String? { playbackError }

    /// Read the current item clock directly. Visual refresh never extrapolates time.
    func lyricPosition(for key: String) -> Double {
        guard let item = player.currentItem, let itemIndex = itemIndices[ObjectIdentifier(item)],
              songs.indices.contains(itemIndex), songs[itemIndex].key == key else { return 0 }
        if let pendingSeek, pendingSeek.item === item { return pendingSeek.seconds }
        let time = player.currentTime().seconds
        return time.isFinite ? max(0, time) : 0
    }

    var canUseExactLyricTiming: Bool {
        guard let item = player.currentItem, let source = itemSources[ObjectIdentifier(item)],
              let song = currentSong else { return true }
        return !isPlayingPreview && (lyricsSong?.source ?? song.source) == source
    }
    var playbackRate: Float { speed }
    var loopMode: String { loop }
    var orderMode: String { order }
    private var loop = "all"
    private var order = "list"
    private var sequence: [Int] = []
    private var itemIndices: [ObjectIdentifier: Int] = [:]
    var activeSource: String? { player.currentItem.flatMap { itemSources[ObjectIdentifier($0)] } }
    var isPlayingPreview: Bool { activeSource == "apple" || activeSource == "spotify" }
    private var itemSources: [ObjectIdentifier: String] = [:]
    private var itemRecordings: [ObjectIdentifier: Song] = [:]
    private var streams: [ObjectIdentifier: MediaStream] = [:]
    private var revision = 0
    private var pipeline: Task<Void, Never>?
    private var wantsPlayback = false
    private var interrupted = false
    private var resumeAfterInterruption = false
    private var speed: Float = 1
    private var ticker: Any?
    private var observations: [NSKeyValueObservation] = []
    private var itemObservation: NSKeyValueObservation?
    private var notifications: [NSObjectProtocol] = []
    private var commands: [(MPRemoteCommand, Any)] = []
    var registeredRemoteCommandCount: Int { commands.count }
    private(set) var nowPlayingSession: MPNowPlayingSession?
    private(set) var itemMetadataUpdateCount = 0
    private(set) var audioActivationCount = 0
    private var sessionID = ""
    private var shuttingDown = false
    private let engineID = UUID().uuidString
    private var preparing = false
    private var preparationTask: UIBackgroundTaskIdentifier = .invalid
    private var preparationTaskGeneration = 0
    var hasPreparationBackgroundTask: Bool { preparationTask != .invalid }
    private var artwork: MPMediaItemArtwork?
    @Published private var playerArtwork: PlayerArtwork?
    private var artworkKey = ""
    private var artworkTask: Task<Void, Never>?
    private var pendingSeek: (item: AVPlayerItem, seconds: Double)?
    private var seekRevision = 0

    var currentArtwork: PlayerArtwork? { artworkKey == currentSong?.key ? playerArtwork : nil }

    init(files: AudioFiles = AudioFiles()) {
        self.files = files
        super.init()
        installPlayerObservers()
        observe(AVAudioSession.interruptionNotification) { [weak self] in self?.interruption($0) }
        observe(AVAudioSession.routeChangeNotification) { [weak self] in self?.routeChanged($0) }
        observe(AVAudioSession.mediaServicesWereResetNotification) { [weak self] _ in self?.resetMediaServices() }
        observe(UIApplication.didBecomeActiveNotification) { [weak self] _ in self?.foregrounded() }
        observe(.AVPlayerItemDidPlayToEndTime) { [weak self] note in self?.didEnd(note) }
        observe(.AVPlayerItemFailedToPlayToEndTime) { [weak self] note in
            guard let item = note.object as? AVPlayerItem else { return }
            self?.itemFailed(item, error: note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)
        }
        observe(.AVPlayerItemPlaybackStalled) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            self.watchRecovery()
        }
        installNowPlayingSession()
    }

    private func installPlayerObservers() {
        // Validate the ending item before the queue discards its clock and
        // error log. The next item still preloads in the native queue.
        player.actionAtItemEnd = .pause
        observations.append(player.observe(\.currentItem, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.currentItemChanged() }
        })
        observations.append(player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                self?.publish()
                if self?.player.timeControlStatus == .waitingToPlayAtSpecifiedRate { self?.watchRecovery() }
                self?.recordMediaEvent("player-time-control-changed")
            }
        })
        observations.append(player.observe(\.status, options: [.new]) { [weak self] player, _ in
            Task { @MainActor in
                guard let self, player === self.player, player.status == .failed, let item = player.currentItem else { return }
                self.itemFailed(item, error: player.error)
            }
        })
        observations.append(player.observe(\.rate, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.publish() }
        })
        // The controls publish whole seconds. The active lyric renderer
        // samples AVPlayer directly at display time.
        ticker = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main) { [weak self] _ in
            Task { @MainActor in self?.publish() }
        }
    }

    private func observe(_ name: Notification.Name, handler: @escaping @MainActor (Notification) -> Void) {
        notifications.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { note in
            Task { @MainActor in handler(note) }
        })
    }

    func handle(_ request: PlaybackRequest) {
        switch request.action {
        case "queue":
            guard let incoming = request.songs, incoming.count <= 10000 else { return }
            if incoming.isEmpty { stop(); return }
            let selected = request.index ?? 0
            guard incoming.isEmpty || incoming.indices.contains(selected) else { return }
            let sameCurrent = !songs.isEmpty && !incoming.isEmpty && songs.indices.contains(index)
                && songs[index] == incoming[selected] && player.currentItem != nil
            let changed = incoming != songs || selected != index || request.loop != loop || request.order != order
            guard changed else { return }
            songs = incoming; index = selected
            if !sameCurrent { savedPosition = 0; recovering = false }
            loop = ["all", "one", "none"].contains(request.loop ?? "") ? request.loop! : "all"
            order = request.order == "random" ? "random" : "list"
            rebuild(keepingCurrent: sameCurrent)
        case "play": play()
        case "pause": pause()
        case "stop": stop()
        case "next": skip(1)
        case "previous": skip(-1)
        case "seek": seek(request.value ?? 0)
        case "rate":
            speed = Float(min(3, max(0.25, request.value ?? 1)))
            startPreparedPlayback()
            publish()
        case "volume": player.volume = Float(min(1, max(0, request.value ?? 1)))
        case "state": publish(includeQueue: true)
        default: break
        }
    }

    private func activate() throws {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
            try session.setActive(true)
            audioActivationCount += 1
            recordMediaEvent("audio-activated")
        } catch {
            recordMediaEvent("audio-activation-failed", extra: ["error_code": String((error as NSError).code)])
            throw error
        }
    }

    func playSongs(_ items: [Song], at selected: Int = 0) {
        guard items.indices.contains(selected) else { return }
        handle(PlaybackRequest(action: "queue", songs: items, index: selected, loop: loop, order: order))
        play()
    }

    func append(_ song: Song, playNext: Bool = false) {
        var updated = songs
        updated.insert(song, at: playNext && !updated.isEmpty ? min(index + 1, updated.count) : updated.count)
        handle(PlaybackRequest(action: "queue", songs: updated, index: index, loop: loop, order: order))
    }

    func replaceCurrentSource(_ song: Song, expectedKey: String) {
        guard currentSong?.key == expectedKey, songs.indices.contains(index) else { return }
        let elapsed = player.currentTime().seconds
        let seconds = pendingSeek?.seconds ?? (elapsed.isFinite ? elapsed : position)
        songs[index] = song
        rebuild(keepingCurrent: false, position: seconds)
    }

    func remove(at offsets: IndexSet) {
        let selected = currentSong
        var updated = songs; updated.remove(atOffsets: offsets)
        let next = selected.flatMap { song in updated.firstIndex(where: { $0.key == song.key }) } ?? min(index, max(0, updated.count - 1))
        handle(PlaybackRequest(action: "queue", songs: updated, index: next, loop: loop, order: order))
    }

    func move(from offsets: IndexSet, to destination: Int) {
        let selected = currentSong
        var updated = songs; updated.move(fromOffsets: offsets, toOffset: destination)
        let next = selected.flatMap { song in updated.firstIndex(where: { $0.key == song.key }) } ?? 0
        handle(PlaybackRequest(action: "queue", songs: updated, index: next, loop: loop, order: order))
    }

    func setMode(loop: String, order: String) {
        handle(PlaybackRequest(action: "queue", songs: songs, index: index, loop: loop, order: order))
        objectWillChange.send()
    }

    var showsPauseControl: Bool { wantsPlayback && !interrupted }

    func togglePlayback() {
        if showsPauseControl { pause() } else { play() }
    }

    func play() {
        guard !songs.isEmpty else { return }
        let retry = playbackError != nil || awaitingNetwork
        awaitingNetwork = false
        // Explicit intent supersedes an unmatched old interruption. Actual
        // audio-session activation is checked below when media is ready.
        interrupted = false; resumeAfterInterruption = false
        playbackError = nil
        wantsPlayback = true
        let missingFile = (player.currentItem?.asset as? AVURLAsset).map { $0.url.isFileURL && !FileManager.default.fileExists(atPath: $0.url.path) } ?? false
        if player.status == .failed || player.currentItem?.status == .failed || missingFile {
            recreatePlayer()
        } else if retry || (player.currentItem == nil && !preparing) {
            rebuild(keepingCurrent: false, position: savedPosition)
        }
        beginPreparationBackgroundTask()
        watchRecovery()
        startPreparedPlayback()
        publish()
        recordMediaEvent("play-requested")
    }

    private func startPreparedPlayback() {
        // rate > 0 on an empty player is a future playback request, not audio
        // playback. Keep the intent local until there is a real, ready item.
        guard wantsPlayback, !interrupted, pendingSeek == nil,
              player.currentItem?.status == .readyToPlay else { return }
        // A positive requested rate may briefly be waiting for output. Do not
        // reactivate audio for each preloaded item during that same request.
        if player.rate != speed {
            do {
                if player.rate == 0 { try activate() }
                player.playImmediately(atRate: speed)
            } catch { fail("暂时无法恢复音频，请稍后点击播放重试。"); return }
        }
        watchRecovery()
        endPreparationBackgroundTask()
    }

    private func beginPreparationBackgroundTask() {
        guard wantsPlayback, !interrupted, player.currentItem?.status != .readyToPlay,
              preparationTask == .invalid else { return }
        preparationTaskGeneration += 1
        let token = preparationTaskGeneration
        preparationTask = UIApplication.shared.beginBackgroundTask(withName: "Prepare native playback") { [weak self] in
            // UIKit guarantees this handler runs synchronously on the main
            // thread. End the task before returning, not in a deferred Task.
            MainActor.assumeIsolated {
                guard let self, self.preparationTaskGeneration == token, self.preparationTask != .invalid else { return }
                self.endPreparationBackgroundTask()
                self.revision += 1; self.pipeline?.cancel(); self.preparing = false; self.sequence.removeAll()
                self.fail("后台音频准备超时，请返回 App 后点击播放重试。")
                self.recordMediaEvent("background-preparation-expired")
            }
        }
        recordMediaEvent("background-preparation-began")
    }

    private func endPreparationBackgroundTask() {
        guard preparationTask != .invalid else { return }
        let task = preparationTask; preparationTask = .invalid
        UIApplication.shared.endBackgroundTask(task)
        recordMediaEvent("background-preparation-ended")
    }

    func pause() {
        endPreparationBackgroundTask()
        rememberPosition()
        recoveryWatchdog?.cancel(); recoveryWatchdog = nil; recovering = false
        wantsPlayback = false
        awaitingNetwork = false
        resumeAfterInterruption = false
        player.pause()
        publish()
        recordMediaEvent("audio-paused")
    }

    func stop() {
        pause(); revision += 1; pipeline?.cancel(); preparing = false
        nowPlayingSession?.automaticallyPublishesNowPlayingInfo = false
        player.removeAllItems(); itemIndices.removeAll(); itemSources.removeAll()
        itemRecordings.removeAll(); streams.removeAll()
        attempts.removeAll(); pendingNext = nil; pendingSeek = nil; seekRevision += 1
        songs = []; sequence = []; index = 0; savedPosition = 0; playbackError = nil
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
        }
        nowPlayingSession?.nowPlayingInfoCenter.nowPlayingInfo = nil
        artworkTask?.cancel(); artwork = nil; playerArtwork = nil; artworkKey = ""
        publish()
        recordMediaEvent("audio-stopped")
    }

    func shutdown() {
        guard !shuttingDown else { return }
        stop()
        shuttingDown = true
        if let ticker { player.removeTimeObserver(ticker); self.ticker = nil }
        observations.removeAll(); itemObservation = nil
        for token in notifications { NotificationCenter.default.removeObserver(token) }
        notifications.removeAll()
        removeNowPlayingSession()
        stateDidChange = nil
    }

    func seek(_ seconds: Double) {
        guard seconds.isFinite, let item = player.currentItem else { return }
        savedPosition = max(0, seconds)
        pendingSeek = (item, savedPosition)
        position = max(0, seconds)
        applyPendingSeek(for: item)
    }

    private func applyPendingSeek(for item: AVPlayerItem) {
        guard item === player.currentItem, item.status == .readyToPlay,
              let pending = pendingSeek, pending.item === item else { return }
        let duration = item.duration.seconds
        let target = max(0, duration.isFinite && duration > 0 ? min(pending.seconds, duration) : pending.seconds)
        seekRevision += 1; let token = seekRevision
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor in
                guard let self, token == self.seekRevision, item === self.player.currentItem else { return }
                self.pendingSeek = nil
                self.startPreparedPlayback()
                self.publish()
                self.recordMediaEvent(finished ? "seek-completed" : "seek-cancelled")
            }
        }
    }

    func skip(_ direction: Int) {
        guard !songs.isEmpty else { return }
        if direction < 0 && player.currentTime().seconds > 3 { seek(0); return }
        if direction > 0, player.items().count > 1 {
            pendingNext = nil
            player.advanceToNextItem()
            publish()
            return
        }
        if direction > 0, order == "random", songs.count > 1 {
            index = songs.indices.filter { $0 != index }.randomElement() ?? index
        } else { index = (index + direction + songs.count) % songs.count }
        rebuild(keepingCurrent: false)
    }

    private func nextIndex(after current: Int) -> Int? {
        if loop == "one" { return current }
        if order == "random" { return songs.indices.filter { $0 != current }.randomElement() ?? current }
        if current + 1 < songs.count { return current + 1 }
        return loop == "all" ? 0 : nil
    }

    /// Preserve the sounding item, timebase and playback intent. Re-resolve only
    /// unplayed items so a late response cannot enqueue the previous service.
    func refreshPendingSources() {
        guard !songs.isEmpty, player.currentItem != nil || preparing else { return }
        let keep = player.currentItem != nil
        rebuild(keepingCurrent: keep, position: keep ? 0 : savedPosition)
    }

    private func rebuild(keepingCurrent: Bool, position: Double = 0, recovery: Attempt? = nil) {
        recoveryWatchdog?.cancel(); recoveryWatchdog = nil
        playbackError = nil
        revision += 1; pipeline?.cancel(); preparing = false
        awaitingNetwork = false
        pendingNext = nil
        recovering = recovery != nil
        let current = keepingCurrent ? player.currentItem : nil
        if current == nil { player.pause() }
        attempts = attempts.filter { $0.key == current.map(ObjectIdentifier.init) }
        if current == nil { pendingSeek = nil; seekRevision += 1; savedPosition = max(0, position) }
        let currentSource = current.flatMap { itemSources[ObjectIdentifier($0)] }
        for item in player.items() where item !== current { player.remove(item) }
        itemIndices = [:]; itemSources = [:]
        itemRecordings = itemRecordings.filter { $0.key == current.map(ObjectIdentifier.init) }
        streams = streams.filter { $0.key == current.map(ObjectIdentifier.init) }
        if let current {
            itemIndices[ObjectIdentifier(current)] = index
            itemSources[ObjectIdentifier(current)] = currentSource
        }
        sequence = current == nil && !songs.isEmpty ? [index] : []
        var cursor = index
        for _ in 0..<1 {
            guard !songs.isEmpty, let next = nextIndex(after: cursor) else { break }
            sequence.append(next); cursor = next
        }
        beginPreparationBackgroundTask()
        fill(position: position, recovery: recovery)
        if current != nil { watchRecovery() }
    }

    // One host may report -1009 while another CDN is reachable. Only the
    // observed device path can turn that into a device-wide offline message.
    private func checked(_ fault: PlaybackFault) -> PlaybackFault {
        if online && fault.kind == .offline { return PlaybackFault(.service, code: fault.code) }
        return fault
    }

    private func prepare(_ song: Song, _ attempt: Attempt, preload: Bool) async throws -> AudioFiles.Prepared {
        let local = ["local", "local-file"].contains(song.source)
        if !attempt.useFallback {
            for pass in 0...1 {
                do {
                    let result = try await files.prepare(song)
                    if !attempt.rejected.contains(result.url) { return result }
                    break
                } catch {
                    try Task.checkCancellation()
                    let fault = checked(PlaybackFault(error, default: .resolution))
                    if preload || local || error is CancellationError { throw error }
                    attempt.cause = fault
                    if !online && fault.transient { throw PlaybackFault(.offline, code: fault.code) }
                    let retry = pass == 0 && fault.transient && !attempt.refreshed
                    diagnose(attempt, fault, song.source, "resolve", retry ? "retry" : "match")
                    if !retry { break }
                    try await Task.sleep(for: .milliseconds(350))
                }
            }
        }
        var request = song
        request.failedRecordings = attempt.excluded
        do {
            let result = try await files.prepare(request, fallback: true)
            guard !attempt.excluded.contains(result.source + ":" + result.id),
                  !attempt.rejected.contains(result.url) else { throw PlaybackFault(.noMatch) }
            // A preview cannot resume a different recording at its full-song offset.
            if savedPosition > 0, ["apple", "spotify"].contains(result.source) { throw PlaybackFault(.preview) }
            return result
        } catch {
            try Task.checkCancellation()
            let fault = checked(PlaybackFault(error, default: .resolution))
            if fault.kind == .noMatch, let original = attempt.cause,
               ![.resolution, .unavailable].contains(original.kind) { throw original }
            throw fault
        }
    }

    private func fill(position: Double = 0, recovery: Attempt? = nil) {
        guard !preparing && !sequence.isEmpty else { return }
        preparing = true
        let token = revision
        pipeline = Task { [weak self] in
            guard let self else { return }
            guard self.revision == token && !Task.isCancelled else { return }
            defer {
                if self.revision == token {
                    self.preparing = false
                }
            }
            var first = true
            while !self.sequence.isEmpty && self.revision == token && !Task.isCancelled {
                let next = self.sequence.removeFirst()
                guard self.songs.indices.contains(next) else { break }
                let song = self.songs[next]
                let preload = self.player.currentItem != nil
                if preload { self.pendingNext = next }
                let attempt = first ? (recovery ?? Attempt()) : Attempt()
                do {
                    let prepared = try await self.prepare(song, attempt, preload: preload)
                    guard self.revision == token && !Task.isCancelled else { return }
                    attempt.address = prepared.url
                    attempt.recording = prepared.source + ":" + prepared.id
                    if prepared.source != song.source {
                        attempt.useFallback = true
                        attempt.switches += 1
                    }
                    let stream = MediaStream(prepared)
                    #if DEBUG
                    if let callback = self.rangeDelivered { stream.observeDelivery(callback) }
                    #endif
                    let item = AVPlayerItem(asset: stream.asset)
                    guard self.player.canInsert(item, after: self.player.items().last) else {
                        throw NativeError.message("无法加入原生播放队列")
                    }
                    let itemID = ObjectIdentifier(item)
                    self.attempts[itemID] = attempt
                    self.itemIndices[itemID] = next
                    self.itemSources[itemID] = prepared.source
                    self.itemRecordings[itemID] = prepared.song
                    self.streams[itemID] = stream
                    self.updateItemMetadata(item, at: next)
                    self.player.insert(item, after: self.player.items().last)
                    if self.nowPlayingSession?.automaticallyPublishesNowPlayingInfo == false {
                        self.nowPlayingSession?.automaticallyPublishesNowPlayingInfo = true
                    }
                    if first && !preload && position > 0 { self.seek(position) }
                    self.startPreparedPlayback()
                    self.message = prepared.source == song.source
                        ? "队列已就绪" : "已准备替代音源"
                    self.publish()
                } catch {
                    guard self.revision == token && !Task.isCancelled else { return }
                    self.sequence.removeAll()
                    if preload {
                        // Leave the sounding item's clock, budget and error untouched.
                        self.recordMediaEvent("preload-deferred")
                    } else {
                        let fault = self.checked(PlaybackFault(error, default: .resolution))
                        self.terminal(attempt, fault, song.source, "resolve")
                    }
                    self.publish()
                    break
                }
                first = false
            }
        }
    }

    private func currentItemChanged() {
        itemObservation = nil
        recoveryWatchdog?.cancel()
        recoveryWatchdog = nil
        let activeIDs = Set(player.items().map(ObjectIdentifier.init))
        attempts = attempts.filter { activeIDs.contains($0.key) }
        itemIndices = itemIndices.filter { activeIDs.contains($0.key) }
        itemSources = itemSources.filter { activeIDs.contains($0.key) }
        itemRecordings = itemRecordings.filter { activeIDs.contains($0.key) }
        streams = streams.filter { activeIDs.contains($0.key) }
        guard let item = player.currentItem, let selected = itemIndices[ObjectIdentifier(item)] else { publish(); return }
        watchRecovery()
        index = selected
        if let pending = pendingSeek, pending.item !== item {
            pendingSeek = nil; seekRevision += 1
        }
        if pendingSeek == nil { savedPosition = 0 }
        loadArtwork()
        itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self, item === self.player.currentItem else { return }
                if item.status == .failed { self.itemFailed(item) }
                else if item.status == .readyToPlay {
                    let actual = item.duration.seconds
                    let expected = Double(self.currentSong?.duration ?? 0)
                    if !self.isPlayingPreview, self.streams[ObjectIdentifier(item)]?.asset.url.isFileURL == false,
                       actual.isFinite, actual > 0, expected >= 45, actual + max(12, expected * 0.1) < expected {
                        self.itemFailed(item, error: PlaybackFault(.truncated))
                        return
                    }
                    self.applyPendingSeek(for: item)
                    self.startPreparedPlayback()
                    self.publish()
                    self.recordMediaEvent("player-item-ready")
                }
            }
        }
        // A native preloaded queue bridges track boundaries even while WKWebView sleeps.
        if pendingNext == nil && !preparing && player.items().count < 2, let last = player.items().last,
           let lastIndex = itemIndices[ObjectIdentifier(last)], let next = nextIndex(after: lastIndex) {
            sequence.append(next); fill()
        }
        publish()
        recordMediaEvent("player-item-changed")
    }

    private func diagnose(_ attempt: Attempt, _ fault: PlaybackFault, _ source: String,
                          _ stage: String, _ action: String) {
        let safe = MediaSessionDiagnostics.playbackSource(source)
        let fields = ["source": safe, "stage": stage, "kind": fault.kind.rawValue,
                      "error_code": String(fault.code), "http": String(fault.status ?? 0),
                      "seconds": String(Int(min(86400, max(0, savedPosition)))), "action": action]
        recordMediaEvent("playback-recovery", extra: fields)
        let line = fields.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        attempt.trace.append(line)
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        lastPlaybackDiagnostic = "Unora Build \(build)\n" + attempt.trace.suffix(10).joined(separator: "\n")
    }

    private func terminal(_ attempt: Attempt, _ fault: PlaybackFault, _ source: String, _ stage: String) {
        let offline = !online && !["local", "local-file"].contains(source) && fault.transient
        let resumeWhenOnline = wantsPlayback && !interrupted
        let issue = offline ? PlaybackFault(.offline, code: fault.code) : fault
        diagnose(attempt, issue, source, stage, offline && wantsPlayback ? "wait-network" : "failed")
        fail(issue.kind.message)
        if issue.kind == .offline && resumeWhenOnline { awaitingNetwork = true }
    }

    func networkChanged(_ connected: Bool) {
        online = connected
        guard connected, awaitingNetwork, !interrupted else { return }
        awaitingNetwork = false
        play()
    }

    private func itemFailed(_ item: AVPlayerItem, error: Error? = nil) {
        let id = ObjectIdentifier(item)
        guard item === player.currentItem, let selected = itemIndices[id], songs.indices.contains(selected),
              let attempt = attempts[id], playbackError == nil else { return }
        index = selected
        let source = activeSource ?? songs[selected].source
        let seconds = player.currentTime().seconds
        savedPosition = pendingSeek?.seconds ?? (seconds.isFinite && seconds > 0 ? seconds : savedPosition)
        let http = item.errorLog()?.events.last?.errorStatusCode ?? 0
        let fault = checked(streams[id]?.lastFailure ?? ((400...599).contains(http)
            ? PlaybackFault(http: http) : PlaybackFault(error ?? item.error)))
        attempt.cause = fault
        guard wantsPlayback, !interrupted else {
            diagnose(attempt, fault, source, "stream", "paused")
            playbackError = fault.kind.message
            publish()
            return
        }
        guard !["local", "local-file"].contains(source), attempt.switches < 4, online, fault.kind != .offline else {
            terminal(attempt, fault, source, "stream")
            return
        }
        if let url = attempt.address, [.expired, .unsupported, .permission].contains(fault.kind) {
            attempt.rejected.insert(url)
        }
        if !attempt.useFallback && !attempt.refreshed && ![.permission, .unsupported].contains(fault.kind) {
            attempt.refreshed = true
            diagnose(attempt, fault, source, "stream", "refresh")
        } else {
            attempt.excluded.insert(attempt.recording)
            attempt.useFallback = true
            diagnose(attempt, fault, source, "stream", "next-match")
        }
        attempt.resumed = false
        if isPlayingPreview && attempt.useFallback { savedPosition = 0 }
        if player.status == .failed { recreatePlayer(recovery: attempt) }
        else { rebuild(keepingCurrent: false, position: savedPosition, recovery: attempt) }
    }

    private func didEnd(_ note: Notification) {
        guard let item = note.object as? AVPlayerItem, item === player.currentItem,
              pendingSeek == nil, playbackError == nil, wantsPlayback, !interrupted else { return }
        let length = item.duration.seconds
        let elapsed = item.currentTime().seconds
        if !isPlayingPreview && length.isFinite && elapsed.isFinite && elapsed + 2 < length {
            itemFailed(item, error: PlaybackFault(.truncated))
            return
        }
        if let attempt = attempts[ObjectIdentifier(item)], let cause = attempt.cause {
            savedPosition = elapsed.isFinite ? max(0, elapsed) : savedPosition
            diagnose(attempt, cause, activeSource ?? "", "end", isPlayingPreview ? "preview-ended" : "completed")
        }
        recoveryWatchdog?.cancel(); recoveryWatchdog = nil
        let next = pendingNext
        pendingNext = nil
        savedPosition = 0
        if player.items().count > 1 {
            player.advanceToNextItem()
        } else if let next {
            // A failed or still-pending preload gets a fresh foreground budget.
            index = next
            rebuild(keepingCurrent: false)
        } else {
            wantsPlayback = false
            player.removeAllItems()
        }
        publish()
    }

    private func interruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            endPreparationBackgroundTask()
            rememberPosition()
            recoveryWatchdog?.cancel(); recoveryWatchdog = nil
            resumeAfterInterruption = wantsPlayback
            interrupted = true; player.pause(); publish()
            recordMediaEvent("interruption-began")
        } else {
            // An explicit play may already have superseded this interruption.
            guard interrupted else { return }
            interrupted = false
            let raw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume)
            let resume = resumeAfterInterruption && wantsPlayback && shouldResume
            resumeAfterInterruption = false
            if resume { play() } else { pause() }
            recordMediaEvent("interruption-ended")
        }
    }

    private func routeChanged(_ note: Notification) {
        let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ?? 0
        if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { pause() }
    }

    private func resetMediaServices() {
        rememberPosition()
        interrupted = false; resumeAfterInterruption = false
        recreatePlayer()
        if wantsPlayback { play() }
    }

    private func rememberPosition() {
        if let pendingSeek { savedPosition = pendingSeek.seconds; return }
        guard player.currentItem != nil else { return }
        let seconds = player.currentTime().seconds
        if seconds.isFinite && seconds > 0 { savedPosition = seconds }
    }

    private func foregrounded() {
        // Never start paused music just because the user opened the app.
        rememberPosition()
        if wantsPlayback && !interrupted { watchRecovery() }
        publish(includeQueue: true)
    }

    private func recreatePlayer(recovery: Attempt? = nil) {
        recoveryWatchdog?.cancel(); recoveryWatchdog = nil
        rememberPosition()
        if let ticker { player.removeTimeObserver(ticker); self.ticker = nil }
        observations.removeAll(); itemObservation = nil
        player.pause()
        removeNowPlayingSession()
        player = AVQueuePlayer()
        installNowPlayingSession()
        installPlayerObservers()
        rebuild(keepingCurrent: false, position: savedPosition, recovery: recovery)
    }

    private func watchRecovery() {
        guard recoveryWatchdog == nil, wantsPlayback, !interrupted, let item = player.currentItem else { return }
        let token = revision
        recoveryWatchdog = Task { [weak self, weak item] in
            var previous = item?.currentTime().seconds ?? 0
            var buffered = 0.0
            var stagnant = 0
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                guard let self, let item, item === self.player.currentItem, token == self.revision,
                      self.wantsPlayback, !self.interrupted, !Task.isCancelled else { return }
                let seconds = item.currentTime().seconds
                let buffer = item.loadedTimeRanges.last.map { CMTimeRangeGetEnd($0.timeRangeValue).seconds } ?? 0
                let moving = seconds.isFinite && (!previous.isFinite || abs(seconds - previous) > 0.05)
                let growing = buffer.isFinite && buffer > buffered + 0.1
                stagnant = moving || growing ? 0 : stagnant + 1
                previous = seconds
                buffered = buffer
                if moving, self.player.timeControlStatus == .playing, let attempt = self.attempts[ObjectIdentifier(item)],
                   !attempt.trace.isEmpty && !attempt.resumed, let cause = attempt.cause {
                    attempt.resumed = true
                    self.rememberPosition()
                    self.diagnose(attempt, cause, self.activeSource ?? "", "stream", "resumed")
                }
                let evaluating = self.player.reasonForWaitingToPlay == .evaluatingBufferingRate
                guard stagnant >= (evaluating ? 4 : 3) else { continue }
                self.recoveryWatchdog = nil
                self.recordMediaEvent("clock-stalled", extra: [
                    "stalls": String(item.accessLog()?.events.last?.numberOfStalls ?? 0)])
                self.itemFailed(item, error: PlaybackFault(.timeout))
                return
            }
        }
    }

    private func fail(_ text: String) { pause(); playbackError = text; message = text; publish() }

    private func loadArtwork() {
        guard let song = currentSong, artworkKey != song.key else { return }
        artworkKey = song.key; artwork = nil; playerArtwork = nil; artworkTask?.cancel()
        guard let url = CoverArt.imageURL(song.cover) else { return }
        let key = song.key
        artworkTask = Task { [weak self] in
            // Artwork is optional; it never participates in audio preparation.
            guard let result = try? await PlayerArtwork.load(from: url),
                  !Task.isCancelled, let self, self.currentSong?.key == key else { return }
            let image = result.image
            self.playerArtwork = result
            self.artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            self.publish()
        }
    }

    private func installNowPlayingSession() {
        let session = MPNowPlayingSession(players: [player])
        // A single session is selected by the system as the default session.
        // Explicit promotion is for choosing among multiple app sessions, not
        // for requesting Dynamic Island presentation when playback starts.
        // The system derives duration, elapsed time and rate from the actual
        // player. Titles/artwork belong to each item, including preloaded ones.
        session.automaticallyPublishesNowPlayingInfo = true
        session.delegate = self
        nowPlayingSession = session
        sessionID = UUID().uuidString
        configureRemoteCommands(session.remoteCommandCenter)
        recordMediaEvent("session-created")
    }

    private func removeNowPlayingSession() {
        for (command, target) in commands { command.removeTarget(target); command.isEnabled = false }
        commands.removeAll()
        guard let session = nowPlayingSession else { return }
        session.delegate = nil
        session.automaticallyPublishesNowPlayingInfo = false
        session.nowPlayingInfoCenter.nowPlayingInfo = nil
        // This entire session is being retired, not edited in place. Let its
        // lifetime own its KVO teardown. Removing every player first caused a
        // reproducible duplicate currentItem-observer removal on iOS 26.5.
        nowPlayingSession = nil
    }

    func recordMediaEvent(_ event: String, command: String? = nil, extra: [String: String] = [:]) {
        let session = AVAudioSession.sharedInstance()
        var fields: [String: String] = [
            "engine": engineID,
            "session": sessionID,
            "session_active": String(nowPlayingSession?.isActive ?? false),
            "can_become_active": String(nowPlayingSession?.canBecomeActive ?? false),
            "session_players": String(nowPlayingSession?.players.count ?? 0),
            "registered_commands": String(commands.count),
            "enabled_commands": String(commands.filter { $0.0.isEnabled }.count),
            "metadata_mode": "player-auto",
            "item_metadata_updates": String(itemMetadataUpdateCount),
            "audio_activations": String(audioActivationCount),
            "item_present": String(player.currentItem != nil),
            "item_status": String(player.currentItem?.status.rawValue ?? -1),
            "time_control_status": String(player.timeControlStatus.rawValue),
            "elapsed": String(player.currentTime().seconds),
            "wants_playback": String(wantsPlayback),
            "background_preparation": String(hasPreparationBackgroundTask),
            "item_metadata_present": String(player.currentItem?.nowPlayingInfo != nil),
            "queue_count": String(songs.count),
            "state": playbackState.rawValue,
            "rate": String(player.rate),
            "category": session.category.rawValue,
            "mixing": String(session.categoryOptions.contains(.mixWithOthers)),
            "app_state": String(UIApplication.shared.applicationState.rawValue),
            "scene_states": UIApplication.shared.connectedScenes.map { String($0.activationState.rawValue) }.sorted().joined(separator: ",")
        ]
        if let command { fields["command"] = command }
        fields.merge(extra) { _, new in new }
        MediaSessionDiagnostics.record(event, fields: fields)
    }

    nonisolated func nowPlayingSessionDidChangeActive(_ session: MPNowPlayingSession) {
        Task { @MainActor [weak self] in
            guard let self, self.nowPlayingSession === session else { return }
            self.recordMediaEvent("ownership-changed")
        }
    }

    nonisolated func nowPlayingSessionDidChangeCanBecomeActive(_ session: MPNowPlayingSession) {
        Task { @MainActor [weak self] in
            guard let self, self.nowPlayingSession === session else { return }
            self.recordMediaEvent("eligibility-changed")
        }
    }

    // Idempotent registration: retain and remove only our own opaque tokens.
    // Public MediaPlayer APIs cannot enumerate handlers installed elsewhere.
    func configureRemoteCommands(_ center: MPRemoteCommandCenter) {
        let expected = remoteCommands(center)
        let actualIDs = commands.map { ObjectIdentifier($0.0) }
        if actualIDs.count == expected.count && Set(actualIDs) == Set(expected.map(ObjectIdentifier.init)) { return }
        for (command, target) in commands { command.removeTarget(target) }
        commands.removeAll()
        func bind(_ command: MPRemoteCommand, name: String, _ action: @escaping @MainActor () -> Void) {
            command.isEnabled = false
            let token = command.addTarget { [weak self] _ in
                guard self != nil else { return .commandFailed }
                Task { @MainActor [weak self] in
                    guard let self, self.player.currentItem != nil, !self.shuttingDown else { return }
                    self.recordMediaEvent("remote-command", command: name)
                    action()
                }
                return .success
            }
            commands.append((command, token))
        }
        bind(center.playCommand, name: "play") { [weak self] in self?.play() }
        bind(center.pauseCommand, name: "pause") { [weak self] in self?.pause() }
        bind(center.togglePlayPauseCommand, name: "toggle") { [weak self] in
            self?.togglePlayback()
        }
        bind(center.nextTrackCommand, name: "next") { [weak self] in self?.skip(1) }
        bind(center.previousTrackCommand, name: "previous") { [weak self] in self?.skip(-1) }
        let token = center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in
                self?.recordMediaEvent("remote-command", command: "seek")
                self?.seek(event.positionTime)
            }
            return .success
        }
        center.changePlaybackPositionCommand.isEnabled = false
        commands.append((center.changePlaybackPositionCommand, token))
    }

    private func remoteCommands(_ center: MPRemoteCommandCenter) -> [MPRemoteCommand] {
        [center.playCommand, center.pauseCommand, center.togglePlayPauseCommand,
         center.nextTrackCommand, center.previousTrackCommand, center.changePlaybackPositionCommand]
    }

    private func updateItemMetadata(_ item: AVPlayerItem, at selected: Int) {
        guard let information = itemMetadata(item, at: selected) else { return }
        guard item.nowPlayingInfo.map({ $0 as NSDictionary })?.isEqual(information as NSDictionary) != true else { return }
        item.nowPlayingInfo = information
        itemMetadataUpdateCount += 1
    }

    private func itemMetadata(_ item: AVPlayerItem, at selected: Int) -> [String: Any]? {
        guard songs.indices.contains(selected) else { return nil }
        let song = songs[selected]
        var information: [String: Any] = [
            MPMediaItemPropertyTitle: song.name, MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyAlbumTitle: song.album,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: speed,
            MPNowPlayingInfoPropertyPlaybackQueueIndex: selected,
            MPNowPlayingInfoPropertyPlaybackQueueCount: songs.count,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyExternalContentIdentifier: song.source + ":" + song.id
        ]
        if item === player.currentItem, artworkKey == song.key, let artwork {
            information[MPMediaItemPropertyArtwork] = artwork
        }
        return information
    }

    func publish(includeQueue: Bool = false) {
        guard !shuttingDown else { return }
        // KVO callbacks hop to MainActor. A rate/timer callback can arrive before
        // currentItemChanged, so read track identity from the same player item
        // as its timing instead of briefly publishing the previous track.
        if let item = player.currentItem, let selected = itemIndices[ObjectIdentifier(item)] {
            if index != selected { index = selected }
        }
        let recording = player.currentItem.flatMap { itemRecordings[ObjectIdentifier($0)] } ?? currentSong
        if lyricsSong != recording { lyricsSong = recording }
        if currentSong?.key != artworkKey { loadArtwork() }
        let elapsed = player.currentTime().seconds
        let duration = player.currentItem?.duration.seconds ?? 0
        let position = pendingSeek?.seconds ?? (elapsed.isFinite ? max(0, elapsed) : savedPosition)
        let length = duration.isFinite ? max(0, duration) : 0
        let playing = player.timeControlStatus == .playing
        if playing && position > 0 && pendingSeek == nil { savedPosition = position }
        if self.position != position { self.position = position }
        if self.duration != length { self.duration = length }
        if self.isPlaying != playing { self.isPlaying = playing }
        let waiting = wantsPlayback && !playing && !interrupted
        if self.waiting != waiting { self.waiting = waiting }
        let nextState: PlaybackState
        if songs.isEmpty { nextState = .idle }
        else if playbackError != nil { nextState = .error }
        else if interrupted { nextState = .interrupted }
        else if playing { nextState = .playing; recovering = false }
        else if recovering { nextState = .recovering }
        else if player.currentItem == nil && preparing { nextState = .preparing }
        else if wantsPlayback { nextState = .buffering }
        else { nextState = player.currentItem?.status == .readyToPlay ? .paused : .ready }
        if playbackState != nextState { playbackState = nextState }
        for item in player.items() {
            if let selected = itemIndices[ObjectIdentifier(item)] { updateItemMetadata(item, at: selected) }
        }
        for (command, _) in commands { command.isEnabled = player.currentItem != nil }
        var state: [String: Any] = ["index": index, "position": position, "duration": length,
                         "playing": playing, "waiting": wantsPlayback && !playing && !interrupted,
                         "rate": speed, "message": message, "readyCount": player.items().count,
                         "loop": loop, "order": order, "state": playbackState.rawValue]
        if includeQueue {
            state["songs"] = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(songs))) ?? []
        }
        if let current = player.currentItem { state["activeSource"] = itemSources[ObjectIdentifier(current)] }
        stateDidChange?(state)
    }
}
