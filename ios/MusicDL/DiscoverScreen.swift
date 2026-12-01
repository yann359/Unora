import SwiftUI

struct DiscoverScreen: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var client: NativeClient
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var requestedDiscovery = false

    private var playlists: [NativeCollection] { client.discoveryPlaylists }
    private var songs: [Song] { client.discoverySongs }
    private var charts: [NativeTopList] { client.discoveryCharts }
    private var noContent: Bool { playlists.isEmpty && songs.isEmpty && charts.isEmpty }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if let feature = playlists.first {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeading(title: "推荐歌单")
                        NavigationLink {
                            CollectionDetailScreen(collection: feature, kind: feature.source == "local" ? "collection" : "playlist")
                        } label: {
                            FeaturedPlaylist(collection: feature, sourceName: sourceName(feature.source))
                        }.buttonStyle(.plain)
                        if playlists.count > 1 {
                            ScrollView(.horizontal) {
                                LazyHStack(alignment: .top, spacing: 14) {
                                    ForEach(playlists.dropFirst(), id: \.identityKey) { item in
                                        NavigationLink {
                                            CollectionDetailScreen(collection: item, kind: item.source == "local" ? "collection" : "playlist")
                                        } label: {
                                            VStack(alignment: .leading, spacing: 8) {
                                                CoverArt(url: item.cover, title: item.name, radius: 12)
                                                    .aspectRatio(1, contentMode: .fit)
                                                Text(item.name).font(.subheadline.weight(.semibold))
                                                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                                                Text(sourceName(item.source)).font(.caption).foregroundStyle(.secondary)
                                            }.frame(width: typeSize.isAccessibilitySize ? 178 : 120, alignment: .leading)
                                        }.buttonStyle(.plain)
                                    }
                                }.scrollTargetLayout()
                            }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
                        }
                    }
                }
                if !songs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            SectionHeading(title: "推荐单曲")
                            if songs.count > 5 {
                                NavigationLink("全部") {
                                    ScrollView { SongRows(songs: songs).padding(.horizontal, 20) }
                                        .background(MusicDesign.canvas(scheme)).navigationTitle("推荐单曲")
                                }.font(.subheadline)
                            }
                        }
                        // Keep the full recommendation queue when starting a song from the preview.
                        SongRows(songs: songs, limit: 5)
                    }
                }
                if !charts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeading(title: "平台排行榜")
                        ForEach(charts.prefix(8), id: \.identityKey) { chart in
                            NavigationLink {
                                SongDetailScreen(title: chart.name, kind: "toplist", id: chart.id, source: chart.source, cover: chart.cover)
                            } label: {
                                HStack(spacing: 12) {
                                    CoverArt(url: chart.cover, title: chart.name, radius: 9).frame(width: 48, height: 48)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(chart.name).font(.headline)
                                        Text(sourceName(chart.source)).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                }.padding(.vertical, 3).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                if noContent && !client.collections.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeading(title: "我的歌单")
                        ForEach(client.collections.prefix(3), id: \.id) { collection in
                            NavigationLink { CollectionDetailScreen(collection: collection, kind: "collection") } label: {
                                HStack {
                                    CoverArt(url: collection.cover, title: collection.name, radius: 8).frame(width: 44, height: 44)
                                    Text(collection.name).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text("\(collection.trackCount) 首").font(.caption).foregroundStyle(.secondary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
                if client.discoveryLoading || (!requestedDiscovery && noContent) {
                    ProgressView("正在更新推荐").font(.subheadline).frame(maxWidth: .infinity)
                } else if noContent && client.discoveryFailures.isEmpty {
                    Label("音乐来源暂无推荐", systemImage: "rectangle.stack").foregroundStyle(.secondary)
                }
                if !client.discoveryFailures.isEmpty {
                    DisclosureGroup("暂时无法连接的来源（\(client.discoveryFailures.count)）") {
                        ForEach(client.discoveryFailures.keys.sorted(), id: \.self) { key in
                            let source = key.split(separator: ":").last.map(String.init) ?? key
                            HStack {
                                Text(sourceName(source) + (key.hasPrefix("toplists:") ? " · 排行榜" : " · 推荐"))
                                Spacer()
                                Button("重试") { Task { await client.loadDiscovery(force: true, key: key) } }
                                    .disabled(client.discoveryLoading)
                            }.padding(.vertical, 5)
                        }
                    }.font(.subheadline)
                }
                NavigationLink { SourceBrowserScreen() } label: {
                    HStack {
                        Label("浏览所有音乐来源", systemImage: "square.grid.2x2")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption)
                    }.font(.subheadline.weight(.semibold)).padding(.vertical, 10).contentShape(Rectangle())
                }
            }.padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 24)
        }
        .background(MusicDesign.canvas(scheme)).navigationTitle("Unora").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.selectedTab = 3 } label: { Image(systemName: "person.crop.circle") }.accessibilityLabel("我的账号")
            }
        }
        .refreshable { await client.loadDiscovery(force: true) }
        .task {
            await client.loadDiscovery()
            requestedDiscovery = true
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await client.loadDiscovery(onlyFailed: true) } }
        }
    }

    private func sourceName(_ source: String) -> String {
        if source == "local" { return "本地音乐" }
        return client.sources.first { $0.id == source }?.name ?? source
    }
}

private struct FeaturedPlaylist: View {
    let collection: NativeCollection
    let sourceName: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var coverSide: CGFloat = 116

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 16))
        layout {
            CoverArt(url: collection.cover, title: collection.name, radius: 12)
                .frame(width: min(coverSide, 145), height: min(coverSide, 145))
            VStack(alignment: .leading, spacing: 8) {
                Text(sourceName).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(collection.name).font(.title3.weight(.bold))
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 3).fixedSize(horizontal: false, vertical: true)
                if !collection.creator.isEmpty {
                    Text(collection.creator).font(.subheadline).foregroundStyle(.secondary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14).background(MusicDesign.panel(scheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

extension NativeCollection { var identityKey: String { source + ":" + id } }
extension NativeTopList { var identityKey: String { source + ":" + id } }
