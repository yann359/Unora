import SwiftUI

@main
struct MusicDLApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var appearance = AppearanceSettings()
    var body: some Scene {
        WindowGroup {
            NativeRoot()
                .environmentObject(model).environmentObject(model.client).environmentObject(model.audio).environmentObject(model.accounts)
                .environmentObject(appearance)
                .environment(\.musicAccent, appearance.theme.color)
                .tint(appearance.theme.color)
                .task {
                    ShortcutPlayback.engine = model.audio
                    await model.start()
                }
                .onOpenURL { url in Task { await model.openURL(url) } }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL { Task { await model.accounts.handleAppleCallback(url) } }
                }
        }
    }
}

struct NativeRoot: View {
    @EnvironmentObject private var client: NativeClient
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @EnvironmentObject private var appearance: AppearanceSettings
    @Environment(\.musicAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var playerTransition
    var body: some View {
        Group {
            if model.isReady {
                if #available(iOS 26.1, *) {
                    tabs.tabViewBottomAccessory(isEnabled: model.hasPlayer) {
                        MiniPlayer().matchedTransitionSource(id: "player", in: playerTransition)
                    }.tabBarMinimizeBehavior(.never)
                } else {
                    tabs
                }
            } else if let error = model.error {
                VStack(spacing: 20) {
                    NativeEmptyState(symbol: "wifi.exclamationmark", title: "暂时没能启动", detail: error)
                    Button("重新连接") { Task { await model.start() } }.buttonStyle(.borderedProminent).foregroundStyle(MusicDesign.onAccent)
                }
            } else {
                VStack(spacing: 16) {
                    Text("Unora").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(accent)
                    ProgressView().accessibilityLabel("正在启动 Unora")
                }
            }
        }
        .background(MusicDesign.canvas(scheme))
        .onChange(of: phase) { _, value in
            if value == .inactive { model.audio.recordMediaEvent("scene-inactive") }
            if value == .background { model.sceneEnteredBackground() }
            if value == .active {
                model.sceneBecameActive()
                Task { await model.resumeConnections() }
            }
        }
        .preferredColorScheme(appearance.appearance.colorScheme)
        .sheet(isPresented: $model.showPlayer) {
            if #available(iOS 18.0, *), !reduceMotion {
                FullPlayer().navigationTransition(.zoom(sourceID: "player", in: playerTransition))
                    .presentationDragIndicator(.visible).presentationCornerRadius(36)
            } else { FullPlayer().presentationDragIndicator(.visible) }
        }
        .overlay(alignment: .top) {
            if let message = model.toast {
                Text(message).font(.subheadline).padding(16).frame(maxWidth: 360)
                    .background(MusicDesign.surface, in: RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 2).padding(.horizontal).padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity)).zIndex(10)
            }
        }
    }
    private var tabs: some View {
        TabView(selection: $model.selectedTab) {
            stack {
                if client.mode == .enhanced { Recommendations() } else { DiscoverScreen() }
            }.tabItem {
                if client.mode == .enhanced { Label("推荐", systemImage: "house") }
                else { Label("发现", systemImage: "rectangle.grid.1x2") }
            }.tag(0)
            stack { SearchScreen() }.tabItem {
                if client.mode == .enhanced { Label("探索", systemImage: "safari") }
                else { Label("搜索", systemImage: "magnifyingglass") }
            }.tag(1)
            stack { LibraryScreen() }.tabItem { Label("音乐库", systemImage: "books.vertical") }.tag(2)
            stack { ProfileScreen() }.tabItem { Label("我的", systemImage: "person.crop.circle") }.tag(3)
        }
    }

    /// On older releases the inset belongs to the selected tab's navigation stack,
    /// so the player stays above the tab bar even on a pushed detail screen.
    @ViewBuilder private func stack<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let stack = NavigationStack { content()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 1)
                    .background(MusicDesign.canvas(scheme), ignoresSafeAreaEdges: .bottom)
                    .allowsHitTesting(false)
            }
        }
            .toolbarBackground(MusicDesign.canvas(scheme), for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
        if #available(iOS 26.1, *) {
            stack
        } else {
            stack.safeAreaInset(edge: .bottom, spacing: 0) {
                if model.hasPlayer {
                    MiniPlayer().matchedTransitionSource(id: "player", in: playerTransition)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(MusicDesign.canvas(scheme))
                }
            }
        }
    }
}
