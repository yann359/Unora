import SwiftUI

struct LyricChoice: Identifiable {
    let id: String
    let name: String
    let timeline: LyricTimeline
    let exact: Bool
    let original: Bool
    var score: Int {
        let lines = timeline.sungLines
        let ratio = lines.filter(\.isWordTimed).count * 100 / max(1, lines.count)
        return (exact && ratio > 0 ? 200 + ratio : timeline.cues.isEmpty ? 0 : 100) + (original ? 10 : 0)
    }

    static func version(_ song: Song) -> String {
        let parts = [song.source, song.id, song.name, song.artist, song.album, String(song.duration)]
        return (try? JSONEncoder().encode(parts))?.packageHash ?? Data(song.key.utf8).packageHash
    }
    static func matches(_ a: Song, _ b: Song) -> Bool {
        func normalize(_ value: String) -> String {
            value.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard a.duration > 0 && b.duration > 0, abs(Double(a.duration) - Double(b.duration)) <= 1 else { return false }
        return zip([a.artist, a.name, a.album], [b.artist, b.name, b.album]).allSatisfy {
            !normalize($0.0).isEmpty && normalize($0.0) == normalize($0.1)
        }
    }
}

struct LyricSettings: View {
    @AppStorage("lyrics.word") var words = true
    @AppStorage("lyrics.translation") var translation = true
    @AppStorage("lyrics.roman") var roman = true
    @AppStorage("lyrics.glow") var glow = true
    @AppStorage("lyrics.strength") var strength = 0.65
    @AppStorage("lyrics.size") var size = 24.0
    var body: some View {
        Section("歌词显示") {
            Toggle("逐字高亮", isOn: $words)
            Toggle("逐字发光", isOn: $glow).disabled(!words)
            LabeledContent("动画强度", value: strength.formatted(.percent.precision(.fractionLength(0))))
            Slider(value: $strength, in: 0...1, step: 0.05).accessibilityLabel("动画强度")
            Stepper("字号 · \(Int(size))", value: $size, in: 16...40, step: 1)
            Toggle("翻译歌词", isOn: $translation)
            Toggle("罗马音", isOn: $roman)
            Button("恢复显示默认值") {
                words = true; translation = true; roman = true; glow = true; strength = 0.65; size = 24
            }
        }
    }
}

struct LyricOptions: View {
    let choices: [LyricChoice]
    let selected: String
    let choose: (String) -> Void
    @Binding var ticks: Int
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("歌词来源") {
                    Picker("来源", selection: Binding(get: { selected }, set: choose)) {
                        Text("智能优选").tag("")
                        ForEach(choices) { item in
                            Text(item.name + (item.exact && item.timeline.hasWordTimings ? " · 逐字" : " · 普通")).tag(item.id)
                        }
                    }.pickerStyle(.inline)
                }
                Section("当前版本时间校准") {
                    LabeledContent("歌词偏移", value: String(format: "%+.1f 秒", Double(ticks) / 10))
                    HStack {
                        Button("提前 0.1 秒") { ticks = min(300, ticks + 1) }
                        Spacer()
                        Button("延后 0.1 秒") { ticks = max(-300, ticks - 1) }
                    }.buttonStyle(.borderless)
                    Button("恢复同步") { ticks = 0 }
                }
                LyricSettings()
            }
            .navigationTitle("歌词选项").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

extension NativeClient {
    func lyricChoice(_ song: Song, original: Bool) async throws -> LyricChoice? {
        let response = try await lyrics(for: song, direct: !original || mode == .enhanced)
        guard !response.text.isEmpty, original || response.sameTrack else { return nil }
        let name = sources.first { $0.id == song.source }?.name ?? (song.source.hasPrefix("local") ? "本地文件" : song.source)
        let parsed = await Task.detached(priority: .userInitiated) { LyricTimeline(LyricLine.parse(response.text, songTitle: song.name)) }.value
        guard !parsed.lines.isEmpty else { throw LyricLoadError.unavailable("歌词内容暂时无法读取，请重试。") }
        return LyricChoice(id: LyricChoice.version(song), name: response.sameTrack ? name : "兼容匹配", timeline: parsed, exact: response.sameTrack, original: original)
    }
}
