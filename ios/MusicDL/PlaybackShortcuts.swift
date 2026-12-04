import AppIntents

/// Shortcuts target the same in-process queue as the lock screen and AirPlay.
/// A cold invocation has no resumable queue in the current storage model.
@MainActor
enum ShortcutPlayback {
    static weak var engine: AudioEngine?

    static func currentQueue() throws -> AudioEngine {
        guard let engine, engine.currentSong != nil else {
            throw NativeError.message("请先在 Unora 里选一首歌。")
        }
        return engine
    }
}

struct ResumeUnoraIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "继续播放"

    @MainActor
    func perform() async throws -> some IntentResult {
        let audio = try ShortcutPlayback.currentQueue()
        audio.play()
        if let error = audio.playerFacingError { throw NativeError.message(error) }
        return .result()
    }
}

struct PauseUnoraIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "暂停播放"

    @MainActor
    func perform() async throws -> some IntentResult {
        try ShortcutPlayback.currentQueue().pause()
        return .result()
    }
}

struct UnoraShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ResumeUnoraIntent(), phrases: ["Resume playback in \(.applicationName)"],
                    shortTitle: "继续播放", systemImageName: "play.fill")
        AppShortcut(intent: PauseUnoraIntent(), phrases: ["Pause playback in \(.applicationName)"],
                    shortTitle: "暂停播放", systemImageName: "pause.fill")
    }
}
