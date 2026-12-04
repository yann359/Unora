import SwiftUI

struct LyricsPane: View {
    let timeline: LyricTimeline
    let songKey: String
    let previewPosition: Double?
    let sameTrack: Bool
    let loading: Bool
    let error: String?
    let retry: () -> Void

    @EnvironmentObject private var audio: AudioEngine
    @Environment(\.scenePhase) private var scenePhase

    private var position: Double { previewPosition ?? audio.lyricPosition(for: songKey) }
    private var running: Bool { scenePhase == .active && audio.isPlaying && previewPosition == nil && !audio.isPlayingPreview }
    private var exact: Bool { sameTrack && timeline.hasWordTimings && audio.canUseExactLyricTiming }

    var body: some View {
        if loading {
            ProgressView("正在读取歌词…")
        } else if let error {
            VStack(spacing: 12) {
                NativeEmptyState(symbol: "text.bubble", title: "歌词暂时不可用", detail: error)
                Button("重试歌词", action: retry).buttonStyle(.bordered)
            }
        } else if timeline.lines.isEmpty {
            NativeEmptyState(symbol: "quote.bubble", title: "暂无歌词", detail: "这首歌暂时没有可用歌词。")
        } else {
            LyricScroll(timeline: timeline, song: audio.currentSong, exact: exact, synchronizes: !audio.isPlayingPreview, running: running,
                        position: { position }, seek: { audio.seek($0) })
        }
    }
}

private struct LyricScroll: View {
    let timeline: LyricTimeline
    let song: Song?
    let exact: Bool
    let synchronizes: Bool
    let running: Bool
    let position: () -> Double
    let seek: (Double) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var rowSpacing = 18.0
    @State private var cue: LyricTimeline.Cue?
    @State private var following = true
    @State private var showingDetails = false

    private var mode: String {
        if timeline.sungLines.isEmpty { return "暂无演唱歌词" }
        if !synchronizes { return "试听模式 · 全文歌词" }
        if timeline.cues.isEmpty { return "全文歌词 · 无同步时间信息" }
        return exact ? "逐字歌词 · 依音源时间轴" : "歌词 · 逐行同步"
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Text(mode).font(.caption).foregroundStyle(.secondary)
                        .accessibilityIdentifier("lyric-timing-mode")
                    Spacer(minLength: 4)
                    if !timeline.details.isEmpty {
                        Button { showingDetails = true } label: {
                            Image(systemName: "info.circle").frame(minWidth: 44, minHeight: 44)
                        }.accessibilityLabel("歌曲详情").accessibilityIdentifier("lyric-details")
                    }
                    if synchronizes && !following {
                        Button {
                            following = true
                            scroll(to: cue, proxy: proxy)
                        } label: {
                            Image(systemName: "location").frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }.accessibilityLabel("跟随播放").accessibilityIdentifier("lyric-follow")
                    }
                }.frame(minHeight: 44)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: rowSpacing) {
                        ForEach(timeline.sungLines) { line in
                            let active = synchronizes && cue?.lines.contains(line.id) == true
                            if let time = line.time, synchronizes {
                                Button {
                                    following = true
                                    seek(time)
                                    move(to: line.id, proxy: proxy)
                                } label: {
                                    lyric(line, active: active)
                                }.buttonStyle(.plain)
                                    .accessibilityLabel(line.text)
                                    .accessibilityAddTraits(active ? .isSelected : [])
                                    .accessibilityIdentifier("lyric-line-\(line.id)")
                                    .id(line.id)
                            } else {
                                lyric(line, active: false).id(line.id)
                            }
                        }
                    }.padding(.vertical, 14)
                }
                .scrollIndicators(.hidden)
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting || phase == .decelerating { following = false }
                }
            }
            .background {
                // This updates only the clear tracking view. The lyric list is invalidated on a cue change.
                if synchronizes && !timeline.cues.isEmpty {
                    TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !running)) { _ in
                        Color.clear.onChange(of: timeline.current(at: position()), initial: true) { _, next in
                            cue = next
                            if following { scroll(to: next, proxy: proxy) }
                        }
                    }.accessibilityHidden(true)
                }
            }
        }
        .sheet(isPresented: $showingDetails) {
            NavigationStack {
                List {
                    if let song {
                        Section {
                            LabeledContent("歌名", value: song.name)
                            if !song.artist.isEmpty { LabeledContent("歌手", value: song.artist) }
                            if !song.album.isEmpty { LabeledContent("专辑", value: song.album) }
                        }
                    }
                    Section("歌词文件署名与资料") {
                        ForEach(timeline.details, id: \.self) { Text($0) }
                    }
                }
                .navigationTitle("歌曲详情")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { showingDetails = false } } }
            }.presentationDetents([.medium, .large])
        }
    }

    private func scroll(to cue: LyricTimeline.Cue?, proxy: ScrollViewProxy) {
        if let target = cue?.lines.first { move(to: target, proxy: proxy) }
        else if let first = timeline.cues.first, position() < first.start, let target = first.lines.first {
            move(to: target, proxy: proxy)
        }
    }

    private func move(to id: Int, proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) { proxy.scrollTo(id, anchor: .center) }
    }

    @ViewBuilder private func lyric(_ line: LyricLine, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if active && exact && line.isWordTimed {
                SungLyric(line: line, running: running, position: position)
            } else {
                Text(line.text)
                    .foregroundStyle((active || !synchronizes || line.time == nil) ? Color.primary : .secondary)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: active)
            }
            ForEach(Array(line.annotations.enumerated()), id: \.offset) { _, annotation in
                Text(verbatim: annotation).font(.body).foregroundStyle(.secondary)
            }
        }
        .font(line.credit ? .footnote.weight(.medium) : .title2.bold())
        .lineSpacing(6).multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct SungLyric: View {
    let line: LyricLine
    let running: Bool
    let position: () -> Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let text = line.segments.reduce(Text(verbatim: "")) { result, segment in
            result + Text(verbatim: segment.text).customAttribute(SungLyricToken(segment: segment))
        }
        TimelineView(.animation(paused: !running)) { _ in
            text.foregroundStyle(.primary)
                .textRenderer(SungLyricRenderer(position: position(), reduceMotion: reduceMotion, highContrast: contrast == .increased))
        }
    }
}

private struct SungLyricToken: TextAttribute {
    let segment: LyricSegment
}

private struct SungLyricRenderer: TextRenderer {
    let position: Double
    let reduceMotion: Bool
    let highContrast: Bool
    var displayPadding: EdgeInsets { EdgeInsets(top: 5, leading: 4, bottom: 2, trailing: 4) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                draw(run, in: context)
            }
        }
    }

    private func draw(_ run: Text.Layout.Run, in context: GraphicsContext) {
        guard let segment = run[SungLyricToken.self]?.segment, let start = segment.start else {
            context.draw(run)
            return
        }
        let progress = segment.progress(at: position)
        if progress >= 1 { context.draw(run); return }

        var tinted = context
        let rect = run.typographicBounds.rect
        if progress > 0, !reduceMotion {
            let onset = min(1, (position - start) / 0.30)
            let lift = sin(.pi * onset)
            tinted.translateBy(x: rect.midX, y: rect.midY - 2 * lift)
            tinted.scaleBy(x: 1 + 0.035 * lift, y: 1 + 0.035 * lift)
            tinted.translateBy(x: -rect.midX, y: -rect.midY)
        }
        var muted = tinted
        muted.opacity *= highContrast ? 0.80 : 0.52
        muted.draw(run)
        guard progress > 0, rect.width > 0 else { return }

        let direction: CGFloat = run.layoutDirection == .rightToLeft ? -1 : 1
        let startX = direction > 0 ? rect.minX : rect.maxX
        let reveal = CGFloat(progress) * rect.width
        let fade = min(8, reveal)
        let solid = CGPoint(x: startX + direction * (reveal - fade), y: rect.midY)
        let edge = CGPoint(x: startX + direction * reveal, y: rect.midY)
        tinted.clipToLayer { mask in
            mask.fill(Path(rect.insetBy(dx: -5, dy: -5)),
                      with: .linearGradient(Gradient(colors: [.white, .clear]), startPoint: solid, endPoint: edge))
        }
        tinted.draw(run)
    }
}
