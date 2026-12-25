import SwiftUI

enum MusicServiceMode: String, CaseIterable {
    case classic, enhanced
    var title: String { self == .classic ? "Unora 经典模式" : "Coda 增强模式" }
}

protocol MusicServiceProvider {
    func permits(_ source: String) -> Bool
    func discovery(_ platforms: [NativeSource]) -> [String]
    func resolve(_ song: Song, fallback: Bool) async throws -> AssetDescriptor
}

struct ClassicProvider: MusicServiceProvider {
    func permits(_ source: String) -> Bool { true }
    func discovery(_ platforms: [NativeSource]) -> [String] {
        ["recommend:netease", "recommend:qq", "toplists:netease"]
    }
    func resolve(_ song: Song, fallback: Bool) async throws -> AssetDescriptor {
        try await GoBridge.resolve(song, fallback: fallback)
    }
}

struct EnhancedProvider: MusicServiceProvider {
    let disabled: Set<String>
    func permits(_ source: String) -> Bool { !disabled.contains(source) }
    func discovery(_ platforms: [NativeSource]) -> [String] {
        platforms.filter { permits($0.id) }.flatMap { platform -> [String] in
            var keys = [String]()
            if platform.recommend { keys.append("recommend:" + platform.id) }
            if platform.toplist { keys.append("toplists:" + platform.id) }
            return keys
        }
    }
    func resolve(_ song: Song, fallback: Bool) async throws -> AssetDescriptor {
        guard permits(song.source) else { throw NativeError.message("此平台已停用，请在插件管理中启用。") }
        var candidate = song
        candidate.alternatives.removeAll { !permits($0.source) }
        if fallback && !disabled.isEmpty {
            // Do not ask the legacy automatic matcher to probe disabled providers.
            throw NativeError.message("已限制自动换源，请选用已启用的平台。")
        }
        return try await GoBridge.resolve(candidate, fallback: fallback)
    }
}

struct ServicePicker: View {
    @EnvironmentObject private var client: NativeClient
    var body: some View {
        Picker("音乐服务模式", selection: Binding(get: { client.mode }, set: { client.switchService($0) })) {
            ForEach(MusicServiceMode.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .accessibilityIdentifier("service-mode")
        .sensoryFeedback(.selection, trigger: client.mode)
        if client.mode == .enhanced {
            NavigationLink { PluginScreen(plugins: client.plugins) } label: { Label("插件管理", systemImage: "puzzlepiece.extension") }
        }
        if let issue = client.serviceIssue { Text(issue).font(.footnote).foregroundStyle(.secondary) }
    }
}
