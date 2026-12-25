import SwiftUI

private struct Mood: Identifiable {
    var id: String { title }
    let title, symbol, query: String
    let primary, accent: Color
    init(_ title: String, _ symbol: String, _ query: String, _ primary: Color, _ accent: Color) {
        self.title = title; self.symbol = symbol; self.query = query; self.primary = primary; self.accent = accent
    }
    static let all = [
        Mood("默认推荐","music.note","",.green,.teal), Mood("熟悉模式","heart.fill","经典老歌",.pink,.red),
        Mood("轻松时刻","wind","轻松",.mint,.teal), Mood("驾车","car.fill","开车",.blue,.indigo),
        Mood("起床","sunrise.fill","早晨",.orange,.red), Mood("专注","headphones","专注纯音乐",.purple,.indigo),
        Mood("助眠模式","moon.zzz.fill","助眠",.indigo,.purple), Mood("动感健身","figure.run","运动",.red,.pink),
        Mood("夜晚","moon.stars.fill","深夜",.blue,.purple), Mood("Chill","leaf.fill","Chill",.teal,.green),
        Mood("快乐","face.smiling.fill","快乐",.orange,.yellow), Mood("雨天","cloud.rain.fill","下雨天",.cyan,.blue)
    ]
}

private struct Aurora: View {
    let a, b: Color
    var body: some View {
        ZStack {
            LinearGradient(colors: [a,b], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color.white.opacity(0.46), .clear], center: UnitPoint(x: 0.08, y: 0.48), startRadius: 0, endRadius: 120)
            RadialGradient(colors: [a,.clear], center: UnitPoint(x: 0.56, y: 0.28), startRadius: 4, endRadius: 98)
            LinearGradient(colors: [.clear,.black.opacity(0.23)], startPoint: .top, endPoint: .bottom)
        }
    }
}

struct Recommendations: View {
    @EnvironmentObject private var client: NativeClient
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric private var tile = 108.0
    @ScaledMetric private var width = 258.0
    private var platforms: [String] {
        var seen = Set<String>()
        return (client.discoverySongs.map(\.source) + client.discoveryPlaylists.map(\.source)).filter { seen.insert($0).inserted }
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("专属精选推荐").font(.title2.bold())
                    if platforms.isEmpty { DiscoveryState() }
                    else {
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 14) {
                                ForEach(Array(platforms.enumerated()), id: \.element) { index, source in
                                    featured(source, index)
                                }
                            }.scrollTargetLayout()
                        }.scrollClipDisabled().scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
                    }
                }
                VStack(alignment: .leading, spacing: 18) {
                    Label("听歌模式", systemImage: "music.note").font(.title2.bold())
                    ScrollView(.horizontal) {
                        LazyHGrid(rows: Array(repeating: GridItem(.fixed(tile), spacing: 10), count: 3), spacing: 10) {
                            ForEach(Mood.all) { mood in
                                NavigationLink { MoodResults(mood: mood) } label: {
                                    VStack(alignment: .leading) {
                                        Image(systemName: mood.symbol).font(.title.weight(.bold))
                                        Spacer()
                                        Text(mood.title).font(.subheadline.bold()).minimumScaleFactor(0.7)
                                    }.padding(12).frame(width: tile, height: tile, alignment: .leading)
                                        .foregroundStyle(.white).background(Aurora(a: mood.primary, b: mood.accent))
                                        .clipShape(RoundedRectangle(cornerRadius: 19))
                                }.buttonStyle(.plain)
                            }
                        }
                    }.scrollIndicators(.hidden)
                }
                if !client.discoverySongs.isEmpty {
                    SectionHeading(title: "推荐单曲")
                    SongRows(songs: client.discoverySongs, limit: 10)
                }
                if !client.discoveryPlaylists.isEmpty {
                    SectionHeading(title: "推荐歌单")
                    Playlists(items: client.discoveryPlaylists)
                }
                if !client.discoveryFailures.isEmpty { DiscoveryState() }
                NavigationLink("浏览所有音乐来源") { SourceBrowserScreen() }
            }.padding(.horizontal,20).padding(.bottom,32)
        }.navigationTitle("推荐").navigationBarTitleDisplayMode(.large)
            .background(MusicDesign.canvas(scheme))
            .refreshable { await client.loadDiscovery(force: true) }
            .task(id: client.serviceRevision) { await client.loadDiscovery() }
    }

    private func featured(_ source: String, _ index: Int) -> some View {
        let songs = client.discoverySongs.filter { $0.source == source }
        let lists = client.discoveryPlaylists.filter { $0.source == source }
        let name = client.sources.first { $0.id == source }?.name ?? "本地音乐"
        var seen = Set<String>()
        let artists = songs.map(\.artist).filter { !$0.isEmpty && seen.insert($0).inserted }
        let color = index % 3
        let w = min(320, width)
        return NavigationLink {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    if !songs.isEmpty { SongRows(songs: songs) }
                    Playlists(items: lists)
                }.padding(.horizontal,20)
            }.navigationTitle(name)
        } label: {
            ZStack {
                Aurora(a: [Color.red,.green,.indigo][color], b: [Color.pink,.yellow,.cyan][color])
                Text(songs.isEmpty ? "精选歌单" : "今日推荐").font(.system(size: w * 0.16, weight: .bold))
                VStack(alignment: .leading, spacing: 4) {
                    Label(name, systemImage: "music.note.list").font(.headline)
                    Spacer()
                    Text(songs.isEmpty ? "平台精选" : "推荐单曲").font(.caption)
                    Text(songs.isEmpty ? lists.prefix(4).map(\.name).joined(separator: "、") : artists.prefix(8).joined(separator: "、"))
                        .lineLimit(2).font(.subheadline.weight(.medium))
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            }.frame(width: w, height: w * 4/3).foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 24)).shadow(color: .black.opacity(0.12), radius: 10, y: 5)
        }.buttonStyle(.plain).accessibilityLabel(name + " · 推荐")
    }
}

private struct DiscoveryState: View {
    @EnvironmentObject private var client: NativeClient
    var body: some View {
        if client.discoveryLoading { ProgressView("正在加载平台内容…") }
        else {
            Button(client.discoveryFailures.isEmpty ? "暂无内容 · 重新加载" : "部分平台暂不可用 · 重试") {
                Task { await client.loadDiscovery(force: true, onlyFailed: !client.discoveryFailures.isEmpty) }
            }
        }
    }
}

private struct Playlists: View {
    let items: [NativeCollection]
    var body: some View {
        ForEach(items, id: \.identityKey) { item in
            NavigationLink {
                CollectionDetailScreen(collection: item, kind: item.source == "local" ? "collection" : "playlist")
            } label: {
                HStack {
                    CoverArt(url: item.cover, title: item.name, radius: 10).frame(width: 54,height: 54)
                    Text(item.name).font(.headline).lineLimit(2)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
            }.buttonStyle(.plain)
        }
    }
}

private struct MoodResults: View {
    let mood: Mood
    @EnvironmentObject private var client: NativeClient
    @StateObject private var session = SearchSession()
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if mood.query.isEmpty {
                    SongRows(songs: client.discoverySongs)
                    Playlists(items: client.discoveryPlaylists)
                    if client.discoverySongs.isEmpty && client.discoveryPlaylists.isEmpty { DiscoveryState() }
                } else {
                    if session.loading { ProgressView("搜索相关歌单…") }
                    if let problem = session.problem { Text(problem) }
                    if let result = session.result { Playlists(items: result.playlists) }
                }
            }.padding(.horizontal,20)
        }.navigationTitle(mood.title).task(id: client.serviceRevision) {
            if mood.query.isEmpty { await client.loadDiscovery() }
            else { session.start(client: client, query: mood.query, kind: "playlist", sources: client.searchSources.filter(\.playlist).map(\.id)) }
        }.onDisappear { session.suspend() }
    }
}

struct ExploreShelf: View {
    let recent: [String]
    let search: (String) -> Void
    @EnvironmentObject private var client: NativeClient
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if !recent.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(recent, id: \.self) { term in
                            Button(term) { search(term) }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
            NavigationLink {
                List(client.discoveryCharts, id: \.identityKey) { item in
                    NavigationLink { ChartDestination(item: item) } label: { Text(item.name) }
                }.navigationTitle("排行榜")
            } label: {
                HStack { Text("排行榜").font(.title2.bold()).foregroundStyle(.primary); Image(systemName: "chevron.right").font(.headline) }
            }
            if client.discoveryCharts.isEmpty { DiscoveryState() }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 20) {
                    ForEach(client.discoveryCharts.prefix(12), id: \.identityKey) { chart in
                        ChartPreview(item: chart).containerRelativeFrame(.horizontal) { width, _ in width * 0.92 }
                    }
                }.scrollTargetLayout()
            }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
            if !client.discoveryPlaylists.isEmpty {
                SectionHeading(title: "精选歌单")
                Playlists(items: Array(client.discoveryPlaylists.prefix(5)))
            }
        }.task(id: client.serviceRevision) { await client.loadDiscovery() }
    }
}

private struct ChartDestination: View {
    let item: NativeTopList
    var body: some View {
        SongDetailScreen(title: item.name, kind: "toplist", id: item.id, source: item.source, cover: item.cover)
    }
}

private struct ChartPreview: View {
    let item: NativeTopList
    @EnvironmentObject private var client: NativeClient
    @EnvironmentObject private var model: AppModel
    @State private var songs: [Song] = []
    @State private var failed = false
    @State private var attempt = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink { ChartDestination(item: item) } label: {
                HStack(spacing: 12) {
                    CoverArt(url: item.cover,title: item.name,radius: 8).frame(width: 46,height: 46)
                    VStack(alignment: .leading) {
                        Text(item.name).font(.headline).lineLimit(1)
                        Text(item.source == "local" ? "本地音乐" : (client.sources.first { $0.id == item.source }?.name ?? item.source)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tint)
                }
            }.buttonStyle(.plain)
            if failed { Button("榜单暂不可用 · 重试") { attempt += 1 } }
            else if songs.isEmpty { ProgressView().frame(minHeight: 200) }
            ForEach(Array(songs.prefix(10).enumerated()), id: \.offset) { index, song in
                Button { model.play(songs, at: index) } label: {
                    HStack(spacing: 12) {
                        CoverArt(url: song.cover, title: song.name, radius: 8).frame(width: 46,height: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(song.name).font(.headline).lineLimit(1)
                            Text(song.artist).foregroundStyle(.secondary).font(.subheadline).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text("\(index+1)").monospacedDigit().foregroundStyle(index < 3 ? Color.accentColor : Color.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.task(id: "\(client.serviceRevision)-\(attempt)") {
            failed = false
            do {
                let list = try await client.detail(kind: "toplist", id: item.id, source: item.source)
                try Task.checkCancellation()
                songs = list; failed = list.isEmpty
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
}
