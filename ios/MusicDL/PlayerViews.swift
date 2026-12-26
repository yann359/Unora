import SwiftUI
import AVKit

struct MiniPlayer: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.musicAccent) private var accent
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var audio: AudioEngine
    var body: some View {
        if let song = audio.currentSong {
            HStack(spacing: 6) {
                Button { model.showPlayer = true } label: { HStack(spacing: 12) {
                    Group {
                        if let art = audio.currentArtwork {
                            Image(uiImage: art.image).resizable().scaledToFill()
                        } else {
                            CoverArt(url: "", title: song.name, radius: 0)
                        }
                    }.frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        if !typeSize.isAccessibilitySize {
                            Text(audio.waiting ? "正在准备音频…" : song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                }.frame(minHeight: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .simultaneousGesture(DragGesture(minimumDistance: 28).onEnded { value in
                        if abs(value.translation.width) > abs(value.translation.height) {
                            audio.skip(value.translation.width < 0 ? 1 : -1)
                        }
                    })
                    .accessibilityLabel("展开播放器")
                    .accessibilityValue("\(song.name)，\(song.artist)")
                    .accessibilityIdentifier("open-player")
                Button { audio.togglePlayback() } label: {
                    Image(systemName: audio.showsPauseControl ? "pause.fill" : "play.fill").font(.title3).frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(accent).accessibilityLabel(audio.showsPauseControl ? "暂停" : "播放")
                    .accessibilityValue(audio.isPlaying ? "正在播放" : audio.waiting ? "正在准备" : "已暂停")
                    .accessibilityIdentifier("mini-player-play-pause")
                Button { audio.skip(1) } label: { Image(systemName: "forward.end.fill").font(.title3).frame(width: 44, height: 44) }
                    .buttonStyle(.plain).accessibilityLabel("下一首")
            }.padding(.leading, 12).padding(.trailing, 6)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(MusicDesign.surface, in: Capsule())
        }
    }
}

struct FullPlayer: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.musicAccent) private var accent
    @EnvironmentObject private var audio: AudioEngine
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var client: NativeClient
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var draftPosition: Double = 0
    @State private var seeking = false
    @State private var lyrics = LyricTimeline()
    @State private var lyricSongKey: String?
    @State private var lyricMatchesTrack = false
    @State private var lyricError: String?
    @State private var lyricLoading = false
    @State private var choices: [LyricChoice] = []
    @State private var selectedLyrics = ""
    @State private var ticks = 0
    @State private var lyricVersion = ""
    @State private var lyricRevision = -1
    @State private var lyricAttempt = 0
    @State private var rate: Double = 1
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var song: Song? { audio.currentSong }
    private var lyricTrack: Song? { audio.lyricsSong ?? song }
    private var trackDuration: Double {
        audio.duration > 0 ? audio.duration : audio.isPlayingPreview ? 0 : Double(song?.duration ?? 0)
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 650
            let inset = min(36, max(18, geometry.size.width * 0.065))
            Group {
                if typeSize.isAccessibilitySize || geometry.size.height < 430 {
                    ScrollView {
                        playerContent(compact: true, stageHeight: max(190, min(310, geometry.size.height * 0.45)))
                    }.scrollIndicators(.hidden)
                } else {
                    playerContent(compact: compact, stageHeight: nil)
                }
            }
            .padding(.horizontal, inset)
            .frame(maxWidth: 550)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            controls.padding(.top, 12).padding(.bottom, 6)
                .frame(maxWidth: .infinity)
        }
        .background { backdrop.ignoresSafeArea() }
        .onAppear { draftPosition = audio.position; rate = Double(audio.playbackRate) }
        .onChange(of: audio.position) { _, value in if !seeking { draftPosition = value } }
        .onChange(of: song?.key) { _, _ in seeking = false; draftPosition = 0 }
        .task(id: "\(client.serviceRevision):\(page == 1):\(lyricTrack?.key ?? ""):\(lyricAttempt)") {
            if page == 1 { await loadLyrics() }
        }
    }

    private var backdrop: some View {
        let tint = audio.currentArtwork?.tint.map { Color(uiColor: $0) } ?? accent
        let strength = contrast == .increased || reduceTransparency ? 0.08 : (scheme == .dark ? 0.40 : 0.26)
        return MusicDesign.canvas(scheme).overlay {
            LinearGradient(colors: [tint.opacity(strength), tint.opacity(strength * 0.52), .clear],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private func playerContent(compact: Bool, stageHeight: CGFloat?) -> some View {
        VStack(spacing: compact ? 8 : 16) {
            header
            ZStack {
                if page == 0 {
                    GeometryReader { bounds in
                        let side = min(bounds.size.width, bounds.size.height, 440)
                        Group {
                            if let art = audio.currentArtwork {
                                Image(uiImage: art.image).resizable().scaledToFill()
                            } else {
                                CoverArt(url: "", title: song?.name ?? "", radius: 0)
                            }
                        }
                        .frame(width: side, height: side)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(scheme == .dark ? 0.22 : 0.12), radius: 10, y: 5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityHidden(true)
                    }
                    .transition(reduceMotion ? .identity : .scale(scale: 0.97).combined(with: .opacity))
                } else if page == 1 {
                    lyricPage.transition(.opacity)
                } else {
                    QueuePane().transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(height: stageHeight)
            metadata
            progress
            transport
            if let error = audio.playerFacingError {
                Text(error).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }.padding(.top, 12).padding(.bottom, 8)
    }

    @ViewBuilder private var lyricPage: some View {
        if let song, lyricSongKey == lyricTrack?.key {
            LyricsPane(timeline: lyrics, songKey: song.key, previewPosition: seeking ? draftPosition : nil,
                       sameTrack: lyricMatchesTrack, loading: lyricLoading,
                       error: lyricError, retry: { lyricAttempt += 1 }, choices: choices, selected: selectedLyrics,
                       choose: { id in
                           selectedLyrics = id
                           UserDefaults.standard.set(id, forKey: "lyric.choice." + lyricVersion)
                           applyLyrics()
                       }, ticks: Binding(get: { ticks }, set: { value in
                           ticks = value
                           UserDefaults.standard.set(value, forKey: "lyric.offset." + lyricVersion + "." + activeLyricID)
                       }))
                .id(song.key)
        } else if song != nil {
            ProgressView("正在读取歌词…")
        } else {
            NativeEmptyState(symbol: "quote.bubble", title: "暂无歌词", detail: "播放歌曲后可查看歌词。")
        }
    }

    private var metadata: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 4))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(song?.name ?? "未选择歌曲").font(.title2.weight(.bold))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                if let artist = song?.artist, !artist.isEmpty {
                    Text(artist).font(.body).foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 32).onEnded { gesture in
                if abs(gesture.translation.width) > 1.5 * abs(gesture.translation.height) {
                    audio.skip(gesture.translation.width < 0 ? 1 : -1)
                }
            })
            if let song {
                HStack(spacing: 0) {
                    Button { model.perform { try await model.favorite(song) } } label: {
                        Image(systemName: "heart").font(.title3).frame(width: 44, height: 44)
                    }.buttonStyle(.plain).accessibilityLabel("收藏当前歌曲")
                    SongActions(song: song)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var progress: some View {
        let position = seeking ? draftPosition : audio.position
        return VStack(spacing: 1) {
            Slider(value: $draftPosition, in: 0...max(1, trackDuration)) { editing in
                seeking = editing
                if !editing { audio.seek(draftPosition) }
            }
            .disabled(trackDuration <= 0)
            .accessibilityLabel("播放进度")
            .accessibilityValue("\(Self.time(position))，共 \(Self.time(trackDuration))")
            HStack {
                Text(Self.time(position))
                Spacer()
                Text("−" + Self.time(max(0, trackDuration - position)))
            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private var transport: some View {
        HStack {
            Button { audio.skip(-1) } label: {
                Image(systemName: "backward.fill").font(.title2).frame(width: 52, height: 48)
            }.accessibilityLabel("上一首")
            Spacer()
            Button { audio.togglePlayback() } label: {
                Image(systemName: audio.showsPauseControl ? "pause.fill" : "play.fill")
                    .font(.system(size: 34, weight: .semibold)).frame(width: 60, height: 52)
                    .contentShape(Rectangle())
            }.accessibilityLabel(audio.showsPauseControl ? "暂停" : "播放")
                .accessibilityValue(audio.isPlaying ? "正在播放" : audio.waiting ? "正在准备" : "已暂停")
                .accessibilityIdentifier("full-player-play-pause")
            Spacer()
            Button { audio.skip(1) } label: {
                Image(systemName: "forward.fill").font(.title2).frame(width: 52, height: 48)
            }.accessibilityLabel("下一首")
        }.frame(maxWidth: 290).buttonStyle(.plain).foregroundStyle(.primary)
    }
    private var sourceName: String {
        guard let source = audio.activeSource ?? song?.source, !source.isEmpty else { return "音频" }
        if source == "local" { return "本地音乐" }
        return client.sources.first(where: { $0.id == source })?.name ?? source
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: { Image(systemName: "chevron.down").font(.headline).frame(width: 44, height: 44) }.accessibilityLabel("收起播放器")
            Spacer()
            VStack(spacing: 2) {
                if let album = song?.album, !album.isEmpty {
                    Text(album).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                Text([sourceName, audio.isPlayingPreview ? "试听" : nil, audio.waiting ? "正在准备" : nil,
                      client.isOfflinePreview ? "界面样例" : nil]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }.accessibilityElement(children: .combine)
            Spacer()
            Menu {
                if let report = audio.lastPlaybackDiagnostic {
                    Button("复制最近播放诊断", systemImage: "doc.on.doc") { UIPasteboard.general.string = report }
                }
                Picker("播放速度", selection: $rate) { ForEach([0.5, 0.75, 1, 1.25, 1.5, 2], id: \.self) { value in Text("\(value, specifier: "%g")×").tag(value) } }
                Button(audio.orderMode == "random" ? "关闭随机播放" : "随机播放", systemImage: "shuffle") { audio.setMode(loop: "all", order: audio.orderMode == "random" ? "list" : "random") }
                Button(audio.loopMode == "one" ? "列表循环" : "单曲循环", systemImage: "repeat.1") { audio.setMode(loop: audio.loopMode == "one" ? "all" : "one", order: "list") }
            } label: { Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 44) }
                .accessibilityLabel("播放选项")
                .onChange(of: rate) { _, value in audio.handle(PlaybackRequest(action: "rate", value: value)) }
        }.buttonStyle(.plain).foregroundStyle(.primary)
    }
    private var controls: some View {
        HStack(spacing: 22) {
            Button { withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { page = page == 1 ? 0 : 1 } } label: {
                Image(systemName: "quote.bubble").font(.title3).frame(width: 48, height: 46)
            }.foregroundStyle(page == 1 ? accent : .primary).accessibilityLabel("歌词").accessibilityAddTraits(page == 1 ? .isSelected : [])
            RoutePicker().frame(width: 48, height: 46).accessibilityLabel("音频输出设备")
            Button { withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { page = page == 2 ? 0 : 2 } } label: {
                Image(systemName: "list.bullet").font(.title3).frame(width: 48, height: 46)
            }.foregroundStyle(page == 2 ? accent : .primary).accessibilityLabel("播放队列").accessibilityAddTraits(page == 2 ? .isSelected : [])
        }.padding(.horizontal, 14).buttonStyle(.plain)
            .modifier(PlayerToolbarMaterial())
            .sensoryFeedback(.selection, trigger: page)
    }
    private var activeLyricID: String {
        choices.first(where: { $0.id == selectedLyrics })?.id ?? choices.first?.id ?? ""
    }

    private func applyLyrics() {
        guard let best = choices.first(where: { $0.id == activeLyricID }) else { return }
        lyrics = best.timeline
        lyricMatchesTrack = best.exact
        ticks = min(300, max(-300, UserDefaults.standard.integer(forKey: "lyric.offset." + lyricVersion + "." + best.id)))
        lyricError = nil
        lyricLoading = false
    }

    private func loadLyrics() async {
        guard let track = lyricTrack else { return }
        let song = (try? await client.measuredRecording(track)) ?? track
        guard !Task.isCancelled, track.key == lyricTrack?.key else { return }
        if lyricRevision == client.serviceRevision, lyricSongKey == song.key, !lyrics.lines.isEmpty { return }
        let revision = client.serviceRevision
        lyricRevision = revision
        lyrics = LyricTimeline(); lyricError = nil; lyricSongKey = song.key
        lyricVersion = LyricChoice.version(song)
        selectedLyrics = UserDefaults.standard.string(forKey: "lyric.choice." + lyricVersion) ?? ""
        choices = []; ticks = 0; lyricLoading = true
        defer { if !Task.isCancelled && revision == client.serviceRevision { lyricLoading = false } }
        var issue: String?
        var seen: Set<String> = [song.key]
        let alternatives = song.alternatives.filter {
            client.provider.permits($0.source) && LyricChoice.matches(song, $0) && seen.insert($0.key).inserted
        }
        for item in [song] + Array(alternatives.prefix(2)) {
            guard !Task.isCancelled, revision == client.serviceRevision else { return }
            do {
                guard let option = try await client.lyricChoice(item, original: item.key == song.key) else { continue }
                guard !Task.isCancelled, lyricTrack?.key == song.key, revision == client.serviceRevision else { return }
                if !choices.contains(where: { $0.id == option.id }) { choices.append(option) }
                choices.sort { $0.score > $1.score }
                applyLyrics()
            } catch let error as LyricLoadError { issue = error.localizedDescription }
            catch { issue = "请检查网络或平台状态，音乐播放不受影响。" }
        }
        for plugin in client.activePlugins {
            guard !Task.isCancelled, revision == client.serviceRevision else { return }
            guard let record = plugin.records.first(where: { $0.matches(song) && !$0.lyrics.isEmpty }),
                  let raw = try? await plugin.invoke("lyrics", record.id),
                  let text = try? JSONDecoder().decode(String.self, from: raw) else { continue }
            let parsed = await Task.detached { LyricTimeline(LyricLine.parse(text, songTitle: song.name)) }.value
            guard !Task.isCancelled, revision == client.serviceRevision, lyricTrack?.key == song.key else { return }
            if !parsed.lines.isEmpty {
                choices.append(LyricChoice(id: plugin.sourceID + "." + plugin.hash, name: plugin.manifest.name.localized, timeline: parsed, exact: true, original: false))
                choices.sort { $0.score > $1.score }
                applyLyrics()
            }
        }
        guard !Task.isCancelled, revision == client.serviceRevision else { return }
        if choices.isEmpty { lyricError = issue }
    }
    static func time(_ seconds: Double) -> String {
        let value = seconds.isFinite ? max(0, Int(seconds)) : 0
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}

private struct PlayerToolbarMaterial: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(MusicDesign.surface, in: Capsule())
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}

struct QueuePane: View {
    @Environment(\.musicAccent) private var accent
    @EnvironmentObject private var audio: AudioEngine
    @State private var clear = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("播放队列").font(.headline)
                Text("\(audio.songs.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Spacer()
                Button("清空", role: .destructive) { clear = true }.font(.caption)
            }.padding(.horizontal, 4)
            List {
                ForEach(Array(audio.songs.enumerated()), id: \.offset) { index, song in
                    Button { audio.playSongs(audio.songs, at: index) } label: {
                        HStack(spacing: 10) {
                            CoverArt(url: song.cover, title: song.name, radius: 8).frame(width: 38, height: 38)
                            VStack(alignment: .leading, spacing: 4) { Text(song.name).font(.subheadline).lineLimit(1); Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                            Spacer()
                            if index == audio.index { Image(systemName: "waveform").foregroundStyle(accent) }
                        }
                    }.buttonStyle(.plain).listRowBackground(Color.clear)
                }.onMove { audio.move(from: $0, to: $1) }.onDelete { audio.remove(at: $0) }
            }.listStyle(.plain).scrollContentBackground(.hidden).environment(\.editMode, .constant(.active))
        }.confirmationDialog("清空当前播放队列？", isPresented: $clear, titleVisibility: .visible) { Button("清空队列并停止播放", role: .destructive) { audio.stop() } }
    }
}

struct RoutePicker: UIViewRepresentable {
    @Environment(\.musicAccent) private var accent
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.activeTintColor = UIColor(accent)
        view.tintColor = .label
        return view
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) { uiView.activeTintColor = UIColor(accent) }
}
