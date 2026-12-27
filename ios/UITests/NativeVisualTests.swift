import XCTest

final class NativeVisualTests: XCTestCase {
    func testEnhancedDiscoveryAndAccounts() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                               "-music.appearance", "light", "-music.service.mode", "enhanced"]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 45))
        app.tabBars.buttons["我的"].tap()
        XCTAssertTrue(app.buttons["插件管理"].waitForExistence(timeout: 8))
        app.buttons["插件管理"].tap()
        XCTAssertTrue(app.navigationBars["插件管理"].waitForExistence(timeout: 8))
        capture("coda-plugins")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["音源账号"].tap()
        XCTAssertTrue(app.navigationBars["账号管理"].waitForExistence(timeout: 8))
        let card = app.buttons["coda-detail-apple"]
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        capture("coda-accounts")
        let toggle = app.buttons["coda-switch-netease"]
        XCTAssertTrue(toggle.isHittable)
        let before = toggle.label
        toggle.tap()
        XCTAssertNotEqual(toggle.label, before)
        toggle.tap()
        XCTAssertEqual(toggle.label, before)
        if !card.isHittable { app.swipeUp() }
        card.tap()
        XCTAssertTrue(app.navigationBars["Apple Music"].waitForExistence(timeout: 6))
        capture("coda-detail")
        app.navigationBars.buttons.firstMatch.tap()
        let login = app.buttons["coda-login"]
        for _ in 0..<4 { if login.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(login.isHittable)
        login.tap()
        XCTAssertTrue(app.navigationBars["登录账号"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["coda-authorize-apple"].waitForExistence(timeout: 4))
        capture("coda-login")
        app.buttons["coda-authorize-spotify"].tap()
        XCTAssertTrue(app.navigationBars["Spotify"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["高级设置"].waitForExistence(timeout: 5))
    }

    func testRealPlaylistTextImportAndRelaunchPersistence() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35))
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["创建歌单"].tap()
        let name = "Import UI " + String(UUID().uuidString.prefix(6))
        let field = app.alerts["新建歌单"].textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap(); field.typeText(name)
        app.alerts["新建歌单"].buttons["创建"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10)); app.staticTexts[name].tap()
        XCTAssertTrue(app.buttons["playlist-add-songs"].waitForExistence(timeout: 8))
        app.buttons["playlist-add-songs"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        let search = app.searchFields.firstMatch
        search.tap(); search.typeText("周杰伦 晴天")
        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "song-selection-row-"))
        XCTAssertTrue(options.element(boundBy: 1).waitForExistence(timeout: 45), "Real providers must return two selectable songs")
        // The preferred source of a recording can change while new providers arrive.
        let spinner = app.descendants(matching: .any)["song-selection-loading"].firstMatch
        XCTAssertTrue(spinner.waitForNonExistence(timeout: 45))
        let firstID = options.element(boundBy: 0).identifier
        let secondID = options.element(boundBy: 1).identifier
        XCTAssertNotEqual(firstID, secondID)
        let first = app.buttons[firstID]
        let second = app.buttons[secondID]
        first.tap()
        let firstSelected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "已选择"), object: first)
        XCTAssertEqual(XCTWaiter.wait(for: [firstSelected], timeout: 5), .completed)
        // Bring a partly clipped row fully above the native bottom search field.
        if !second.isHittable || second.frame.maxY >= search.frame.minY {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: search.frame.minY - 20))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 180))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        let done = app.buttons["song-selection-done"]
        second.tap()
        let twoSelected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "完成 (2)"), object: done)
        XCTAssertEqual(XCTWaiter.wait(for: [twoSelected], timeout: 8), .completed)
        XCTAssertTrue(done.isHittable, "Commit must remain reachable with the search keyboard visible")
        done.tap()
        XCTAssertTrue(app.buttons["playlist-import"].waitForExistence(timeout: 25))
        // Result rows may be re-laid out as more providers finish. Verify the exact IDs saved to the playlist.
        for identifier in [firstID, secondID] {
            let prefix = String(identifier.dropFirst("song-selection-row-".count)) + ":"
            let added = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
            XCTAssertTrue(added.waitForExistence(timeout: 8), "The selected song must be saved to the playlist: \(identifier)")
        }
        capture("playlist-native-real-search-multiple-added")
        app.buttons["playlist-import"].tap()
        app.buttons["粘贴歌曲列表"].tap()
        let editor = app.textViews["playlist-import-text"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5)); editor.tap()
        editor.typeText("Unora Test Artist - Import Verification Track")
        app.buttons["读取并预览"].tap()
        XCTAssertTrue(app.buttons["playlist-import-confirm"].waitForExistence(timeout: 10))
        capture("playlist-import-native-preview")
        app.buttons["playlist-import-confirm"].tap()
        app.buttons["确认导入"].tap()
        XCTAssertTrue(app.navigationBars["导入结果"].waitForExistence(timeout: 10))
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "导入完成"), object: app.staticTexts["playlist-import-phase"])
        XCTAssertEqual(XCTWaiter.wait(for: [saved], timeout: 15), .completed, "Wait for the actual SQLite commit before terminating the app")
        capture("playlist-import-native-result")
        app.terminate(); app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35)); app.tabBars.buttons["音乐库"].tap()
        XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 8)); app.staticTexts[name].tap()
        for _ in 0..<3 { if app.staticTexts["Import Verification Track"].exists { break }; app.swipeUp() }
        XCTAssertTrue(app.staticTexts["Import Verification Track"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "暂不可播放")).firstMatch.exists)
        capture("playlist-import-native-persisted")
        app.terminate()
    }

    func testRealNativeStartupAndRestoredSourcesWithoutPreview() {
        let app = XCUIApplication()
        // Runs the real C ABI startup/SQLite/bootstrap path; no UI fixtures.
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35))
        XCTAssertEqual(app.webViews.count, 0)
        XCTAssertFalse(app.buttons["展开播放器"].exists)
        app.tabBars.buttons["我的"].tap()
        app.buttons["全部音乐来源"].tap()
        XCTAssertTrue(app.buttons["music-source-netease"].waitForExistence(timeout: 5))
        for _ in 0..<5 { if app.buttons["music-source-bilibili"].exists { break }; app.swipeUp() }
        XCTAssertTrue(app.buttons["music-source-bilibili"].exists)
        capture("real-native-startup-all-sources")
        app.terminate()
    }

    func testRealKeyboardSearchClearAndBackgroundReturn() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-native-startup", "--native-network-trace", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35))
        app.tabBars.buttons["搜索"].tap()
        app.buttons["音源"].tap()
        // Public providers can be temporarily unavailable. Exercise the normal
        // aggregate flow here; the real single-source timeout remains recorded.
        app.buttons["选择全部来源"].tap()
        app.buttons["完成"].tap()
        let field = app.searchFields.firstMatch
        if !field.exists { app.swipeDown() }
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("周杰伦\n")
        let finished = app.buttons["search-song-0"]
        XCTAssertTrue(finished.waitForExistence(timeout: 30), "Real keyboard search did not show provider results")
        XCTAssertFalse(app.staticTexts["最近搜索"].exists)
        capture("search-real-keyboard-results")
        finished.tap()
        XCTAssertTrue(app.buttons["展开播放器"].waitForExistence(timeout: 10), "Real search result did not enter the existing player queue")
        capture("search-real-player-queue")
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(finished.waitForExistence(timeout: 8))
        XCTAssertTrue(app.tabBars.buttons["搜索"].isSelected)
        XCTAssertFalse(app.buttons["收起播放器"].exists)
        field.tap()
        let idle = NSPredicate { _, _ in
            app.staticTexts["最近搜索"].exists || app.descendants(matching: .any)["search-idle"].exists
        }
        if field.buttons["清除文本"].exists { field.buttons["清除文本"].tap() }
        if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: idle, object: nil)], timeout: 3) != .completed {
            // The native text field can keep its query if its clear control
            // moves during keyboard appearance. Use text editing as well.
            field.tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "周杰伦".count))
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: idle, object: nil)], timeout: 8), .completed)
        }
        capture("search-real-cleared")
        app.terminate()
    }

    func testRealSearchWithNoSourcesAndEmptyLocalResults() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35))
        app.tabBars.buttons["搜索"].tap()
        app.buttons["音源"].tap()
        app.buttons["取消全选"].tap()
        app.buttons["完成"].tap()
        let field = app.searchFields.firstMatch
        field.tap()
        field.typeText("unora-" + UUID().uuidString + "\n")
        XCTAssertTrue(app.buttons["选择音源"].waitForExistence(timeout: 5))
        app.buttons["选择音源"].tap()
        let local = app.buttons["本地音乐"]
        for _ in 0..<6 { if local.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(local.isHittable)
        local.tap()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["没有找到匹配结果"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["search-song-0"].exists)
        // Local album lookup is unsupported. Changing kind must keep the saved filter
        // and offer a correction rather than submitting an unsupported request.
        app.segmentedControls.buttons["专辑"].tap()
        XCTAssertTrue(app.buttons["选择音源"].waitForExistence(timeout: 5))
        app.buttons["选择音源"].tap()
        for _ in 0..<6 { if app.buttons["选择全部来源"].isHittable { break }; app.swipeDown() }
        app.buttons["选择全部来源"].tap()
        app.buttons["完成"].tap()
    }

    private func open(_ style: String, emptyPlayer: Bool = false, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-music.appearance", style, "-music.themeColor", "resonance"]
        if emptyPlayer { app.launchArguments.append("--ui-empty-player") }
        app.launchArguments += extra
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        return app
    }
    private func capture(_ title: String) {
        if ProcessInfo.processInfo.environment["UNORA_ACCOUNTS_ONLY"] == "1" && !title.hasPrefix("coda-") { return }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = title; attachment.lifetime = .keepAlways; add(attachment)
    }
    // Real startup and provider data. These frames can be used for the public project page.
    // The other visual tests explicitly opt into fixtures for deterministic regression coverage.
    func testBrandScreensOnRealStartup() {
        let app = XCUIApplication()
        defer { app.terminate() }
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                               "-music.appearance", "light", "-music.themeColor", "resonance"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 35))
        app.tabBars.buttons["发现"].tap()
        // When the network is unavailable the captured screen honestly shows that state.
        let settled = NSPredicate { _, _ in
            app.staticTexts["推荐歌单"].exists || app.staticTexts["推荐单曲"].exists ||
                app.staticTexts["平台排行榜"].exists || app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "暂时无法连接的来源")).firstMatch.exists ||
                app.staticTexts["音乐来源暂无推荐"].exists
        }
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: settled, object: nil)], timeout: 22)
        capture("unora-public-discover-light")
        app.tabBars.buttons["搜索"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        capture("unora-public-search-light")
        app.tabBars.buttons["音乐库"].tap()
        XCTAssertTrue(app.buttons["本地音乐"].waitForExistence(timeout: 5))
        capture("unora-public-library-light")
        app.tabBars.buttons["我的"].tap()
        XCTAssertTrue(app.buttons["appearance-settings"].waitForExistence(timeout: 5))
        capture("unora-public-profile-light")
    }

    func testSearchFilterAtAccessibilitySize() {
        let app = open("system", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        defer { app.terminate() }
        app.tabBars.buttons["搜索"].tap()
        let filter = app.buttons["音源"]
        XCTAssertTrue(filter.waitForExistence(timeout: 5))
        XCTAssertTrue(filter.isHittable)
        XCTAssertGreaterThanOrEqual(filter.frame.minX, app.frame.minX - 1)
        XCTAssertLessThanOrEqual(filter.frame.maxX, app.frame.maxX + 1)
        capture("search-accessibility-xl-system-fixture")
        filter.tap()
        XCTAssertTrue(app.buttons["选择全部来源"].waitForExistence(timeout: 5))
        app.buttons["完成"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.exists)
    }

    func testNativeLightNavigationAndPlayer() {
        let app = open("light")
        capture("01-discover-light-fixture")
        XCTAssertEqual(app.webViews.count, 0)
        app.tabBars.buttons["搜索"].tap(); capture("02-search-light-fixture")
        app.tabBars.buttons["音乐库"].tap(); capture("03-library-light-fixture")
        app.tabBars.buttons["我的"].tap(); capture("04-profile-light-fixture")
        XCTAssertTrue(app.buttons["展开播放器"].waitForExistence(timeout: 8))
        app.buttons["展开播放器"].tap()
        XCTAssertTrue(app.buttons["收起播放器"].waitForExistence(timeout: 8))
        capture("05-player-light-fixture")
        app.buttons["歌词"].tap(); capture("06-lyrics-light-fixture")
        app.buttons["播放队列"].tap(); capture("07-queue-light-fixture")
    }
    func testNativeDarkAppearance() {
        let app = open("dark")
        capture("08-discover-dark-fixture")
        XCTAssertTrue(app.buttons["展开播放器"].waitForExistence(timeout: 8))
        app.buttons["展开播放器"].tap()
        XCTAssertTrue(app.buttons["收起播放器"].waitForExistence(timeout: 8))
        capture("09-player-dark-fixture")
    }

    func testColdEmptyPlayerNavigationAndPlaybackLifecycleLight() {
        verifyColdEmptyPlayerLifecycle(style: "light")
    }

    func testColdEmptyPlayerNavigationAndPlaybackLifecycleDark() {
        verifyColdEmptyPlayerLifecycle(style: "dark")
    }

    private func verifyColdEmptyPlayerLifecycle(style: String) {
        let app = open(style, emptyPlayer: true)
        defer { app.terminate() }
        XCTAssertFalse(app.buttons["展开播放器"].exists)
        capture("empty-discover-\(style)")
        let tabFrame = app.tabBars.firstMatch.frame
        for tab in ["搜索", "音乐库", "我的", "发现"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertFalse(app.buttons["展开播放器"].exists)
            XCTAssertEqual(app.tabBars.firstMatch.frame, tabFrame)
        }
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["本地音乐"].tap()
        let song = app.buttons["local:preview-firstlight:"]
        XCTAssertTrue(song.waitForExistence(timeout: 8)); song.tap()
        XCTAssertTrue(app.buttons["展开播放器"].waitForExistence(timeout: 8))
        let miniControl = app.buttons["mini-player-play-pause"]
        if miniControl.label != "播放" {
            guard tapVisibleAccessory(app, id: "mini-player-play-pause") else { return }
        }
        let paused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "播放"), object: miniControl)
        XCTAssertEqual(XCTWaiter.wait(for: [paused], timeout: 8), .completed)
        XCTAssertTrue(app.buttons["展开播放器"].exists)
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(song.waitForExistence(timeout: 8))
        XCTAssertTrue(app.tabBars.buttons["音乐库"].isSelected)
        XCTAssertFalse(app.buttons["收起播放器"].exists)
        capture("accessory-before-reopen-\(style)")
        guard tapVisibleAccessory(app, id: "open-player") else { return }
        // An actual expanded view, rather than a successful tap call, proves navigation.
        guard app.buttons["收起播放器"].waitForExistence(timeout: 8) else {
            XCTFail("Visible accessory touch did not open the player")
            return
        }
        app.buttons["播放队列"].tap()
        app.buttons["清空"].tap()
        app.buttons["清空队列并停止播放"].tap()
        app.buttons["收起播放器"].tap()
        XCTAssertFalse(app.buttons["展开播放器"].exists)
        capture("cleared-player-\(style)")
    }

    /// iOS 26's zoom/bottom accessory can publish a stale AX activation point.
    /// Touch the current visible frame, then assert the actual UI/state outcome.
    /// If the button's frame is invalid, use its observed accessory ancestor and
    /// MiniPlayer's unchanged 12pt padding / 12pt gaps / 44pt and 40pt controls.
    private func tapVisibleAccessory(_ app: XCUIApplication, id: String) -> Bool {
        let button = app.buttons[id]
        guard button.waitForExistence(timeout: 8) else { XCTFail("Missing accessory control: \(id)"); return false }
        let window = app.frame
        func visible(_ rect: CGRect) -> Bool {
            rect.minX.isFinite && rect.minY.isFinite && rect.width.isFinite && rect.height.isFinite &&
                rect.width > 0 && rect.height > 0 && window.insetBy(dx: -1, dy: -1).contains(rect)
        }
        let frame = button.frame
        let point: CGPoint
        if visible(frame) {
            point = CGPoint(x: frame.midX, y: frame.midY)
        } else {
            let ancestors = app.otherElements.containing(.button, identifier: "open-player").allElementsBoundByIndex
                .map(\.frame).filter { visible($0) && $0.width > window.width * 0.6 && (40...80).contains($0.height) && $0.minY > window.height * 0.6 }
            guard let accessory = ancestors.min(by: { $0.height < $1.height }) else {
                XCTFail("No observed visible accessory frame for \(id)")
                return false
            }
            if id == "open-player" {
                let openingWidth = accessory.width - 24 - 44 - 40 - 24
                point = CGPoint(x: accessory.minX + 12 + openingWidth / 2, y: accessory.midY)
            } else {
                point = CGPoint(x: accessory.maxX - 12 - 40 - 12 - 22, y: accessory.midY)
            }
        }
        guard window.contains(point) else { XCTFail("Accessory touch point outside app"); return false }
        print("[ui-accessory-touch] id=\(id) frame=\(frame) point=\(point)")
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - window.minX, dy: point.y - window.minY)).tap()
        return true
    }

    func testLyricsShowCreditsOnlyInDetailsAndKeepRepeatedChorus() {
        let app = open("light", extra: ["--ui-lyrics-duplicates"])
        guard tapVisibleAccessory(app, id: "open-player") else { return }
        XCTAssertTrue(app.buttons["收起播放器"].waitForExistence(timeout: 8))
        app.buttons["歌词"].tap()
        let details = app.buttons["lyric-details"]
        guard details.waitForExistence(timeout: 8) else { XCTFail("Missing lyric details button"); return }
        XCTAssertFalse(app.staticTexts["作曲：周杰伦"].exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", "重复副歌")).count, 2)
        details.tap()
        XCTAssertTrue(app.staticTexts["作曲：周杰伦"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "作曲：周杰伦")).count, 1)
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "编曲：林迈可")).count, 1)
        capture("deduplicated-credits-preserved-chorus")
    }

    func testWordLyricsFollowRealPlayerClockAndResetForNextTrack() {
        let app = open("dark", emptyPlayer: true, extra: ["--ui-word-lyrics"])
        defer { app.terminate() }
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["本地音乐"].tap()
        let song = app.buttons["local:preview-firstlight:"]
        XCTAssertTrue(song.waitForExistence(timeout: 8))
        song.tap()
        guard tapVisibleAccessory(app, id: "open-player") else { return }
        let lyrics = app.buttons["歌词"]
        let play = app.buttons["full-player-play-pause"]
        XCTAssertTrue(lyrics.waitForExistence(timeout: 8))
        guard play.waitForExistence(timeout: 8) else { XCTFail("Missing expanded play control"); return }
        XCTAssertGreaterThanOrEqual(lyrics.frame.minY - play.frame.maxY, 8)
        XCTAssertLessThan(app.frame.maxY - lyrics.frame.maxY, 90)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "队列就绪")).firstMatch.exists)
        lyrics.tap()
        let mode = app.staticTexts["lyric-timing-mode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 8))
        XCTAssertTrue(mode.label.contains("逐字"))
        XCTAssertTrue(app.buttons["full-player-play-pause"].waitForExistence(timeout: 5))
        XCTAssertEqual(play.label, "暂停")
        play.tap()
        let second = app.buttons["lyric-line-1"]
        XCTAssertTrue(second.waitForExistence(timeout: 6))
        second.tap()
        let lineSeek = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in second.exists && second.isSelected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [lineSeek], timeout: 5), .completed)
        XCTAssertEqual(play.label, "播放")
        capture("unora-word-lyrics-paused-seek")
        let progress = app.sliders["播放进度"]
        XCTAssertTrue(progress.exists)
        // The iOS 26 glass thumb is inset from the edges. A short fixed
        // coordinate gesture can end in the previous verse under load.
        func elapsed() -> Int {
            let counter = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^0:[0-9]{2}$")).firstMatch
            let display = counter.exists ? counter.label : (progress.value as? String ?? "")
            let clock = display.prefix { $0.isNumber || $0 == ":" }.split(separator: ":")
            return clock.count == 2 ? (Int(clock[0]) ?? 0) * 60 + (Int(clock[1]) ?? 0) : -1
        }
        XCTAssertEqual(Double(elapsed()), 15, accuracy: 1)
        for _ in 0..<3 {
            let seconds = elapsed()
            if seconds >= 45 { break }
            let x = 0.05 + 0.9 * Double(max(0, seconds)) / 60
            let thumb = progress.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5))
            let end = progress.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
            thumb.press(forDuration: 0.25, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertGreaterThanOrEqual(elapsed(), 45, "The slider did not reach the third verse")
        let third = app.buttons["lyric-line-2"]
        let scrubbed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in third.exists && third.isSelected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [scrubbed], timeout: 5), .completed)
        XCTAssertEqual(play.label, "播放")
        capture("unora-word-lyrics-paused-scrub")
        play.tap()
        XCTAssertEqual(play.label, "暂停")
        app.buttons["下一首"].firstMatch.tap()
        XCTAssertTrue(app.buttons["lyric-line-0"].waitForExistence(timeout: 8))
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "逐行"), object: mode)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 8), .completed)
        XCTAssertFalse(app.buttons["你好 Unora"].exists)
        capture("unora-lyric-source-line-only")
    }

    func testSystemMediaIslandTapWhenExposedBySimulator() throws {
        let app = open("light", emptyPlayer: true)
        defer { app.terminate() }
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["本地音乐"].tap()
        let song = app.buttons["local:preview-firstlight:"]
        XCTAssertTrue(song.waitForExistence(timeout: 8)); song.tap()
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout: 8))
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "正在播放"), object: app.buttons["暂停"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 8), .completed)
        // Preserve both states for comparison even if system accessibility is
        // unavailable. A passing in-app playback test cannot prove the visual
        // foreground-to-Home handoff requested by the user.
        capture("system-media-playing-inside-app-before-home")
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // Use a real system accessibility target. Never equate app.activate()
        // or a guessed coordinate with a successful Dynamic Island tap.
        // Match track content, not the app name: a Home Screen app icon is
        // not evidence of a system media-island interaction.
        let media = springboard.buttons.matching(NSPredicate(format: "label CONTAINS %@", "第一缕晨光")).firstMatch
        let exposed = media.waitForExistence(timeout: 8)
        let systemShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        systemShot.name = "system-media-home-probe"; systemShot.lifetime = .keepAlways; add(systemShot)
        guard exposed else {
            throw XCTSkip("Simulator does not expose an identifiable system media island; iPhone tap/long-press remains unverified.")
        }
        media.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 8), "System media tap did not activate Unora")
        XCTAssertTrue(song.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["收起播放器"].exists)
        capture("system-media-tap-restored-page")
    }

    func testSystemMediaIslandLongPressControlsWhenExposedBySimulator() throws {
        let app = open("light", emptyPlayer: true)
        defer { app.terminate() }
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["本地音乐"].tap()
        let song = app.buttons["local:preview-firstlight:"]
        XCTAssertTrue(song.waitForExistence(timeout: 8)); song.tap()
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout: 8))
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "正在播放"), object: app.buttons["暂停"])
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 8), .completed)
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let media = springboard.buttons.matching(NSPredicate(format: "label CONTAINS %@", "第一缕晨光")).firstMatch
        guard media.waitForExistence(timeout: 8) else {
            throw XCTSkip("Simulator does not expose the track's media island; long-press requires iPhone verification.")
        }
        media.press(forDuration: 1)
        let expanded = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        expanded.name = "system-media-long-press-probe"; expanded.lifetime = .keepAlways; add(expanded)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5), "Long-press should expand system controls without opening the app")
        let pause = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["暂停", "Pause"])).firstMatch
        guard pause.waitForExistence(timeout: 5) else {
            throw XCTSkip("Expanded system controls are not accessible in this simulator; pause/resume remains unverified.")
        }
        pause.tap()
        let play = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["播放", "Play"])).firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        // app.activate is only for verifying the resulting app state here;
        // the separate tap test is the evidence for system-to-app activation.
        app.activate()
        XCTAssertTrue(song.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["收起播放器"].exists)
        XCTAssertTrue(app.buttons["暂停"].waitForExistence(timeout: 5))
    }

    func testAllAccountsAndOfficialAuthorizationEntrypoints() {
        let app = open("light")
        app.tabBars.buttons["我的"].tap()
        let ids = ["netease", "apple", "qq", "soda", "kugou", "spotify"]
        app.buttons["全部音乐来源"].tap()
        for id in ids { XCTAssertTrue(app.buttons["music-source-" + id].exists) }
        for _ in 0..<5 { if app.buttons["music-source-bilibili"].exists { break }; app.swipeUp() }
        XCTAssertTrue(app.buttons["music-source-bilibili"].waitForExistence(timeout: 3))
        app.navigationBars.buttons["我的"].tap()
        app.buttons["音源账号"].tap()
        for id in ids { XCTAssertTrue(app.buttons["account-source-" + id].exists) }

        app.buttons["account-source-apple"].tap()
        XCTAssertTrue(app.buttons["apple-system-authorize"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["apple-system-authorize"].isHittable)
        expandAccountSection("浏览器连接与开发者配置", in: app)
        XCTAssertTrue(app.buttons["apple-browser-connect"].exists)
        capture("official-apple-browser-system-separate-unconfigured")
        XCTAssertEqual(app.secureTextFields.count, 0)
        app.navigationBars.buttons["音源账号"].tap()
        app.buttons["account-source-spotify"].tap()
        expandAccountSection("开发者配置", in: app)
        XCTAssertTrue(app.textFields["spotify-client-id"].exists)
        XCTAssertEqual(app.secureTextFields.count, 0)
        capture("official-accounts-spotify-pending")
        app.navigationBars.buttons["音源账号"].tap()
        for id in ["qq", "netease", "soda", "kuwo"] {
            app.buttons["account-source-" + id].tap()
            XCTAssertTrue(app.buttons["验证连接"].waitForExistence(timeout: 5))
            app.navigationBars.buttons["音源账号"].tap()
        }
    }

    private func expandAccountSection(_ title: String, in app: XCUIApplication) {
        let control = app.buttons[title]
        for _ in 0..<5 { if control.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(control.isHittable)
        control.tap()
    }

    func testAppleBrowserMissingServiceShowsRealConfigurationFailure() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-native-startup", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 30))
        app.tabBars.buttons["我的"].tap()
        app.buttons["音源账号"].tap()
        app.buttons["account-source-apple"].tap()
        XCTAssertTrue(app.buttons["apple-system-authorize"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["apple-system-authorize"].isHittable)
        expandAccountSection("浏览器连接与开发者配置", in: app)
        let connect = app.buttons["apple-browser-connect"]
        for _ in 0..<5 { if connect.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(connect.isHittable)
        connect.tap()
        let status = app.staticTexts["apple-browser-state"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.contains("服务配置不可用"))
        XCTAssertEqual(app.secureTextFields.count, 0)
        capture("apple-browser-real-service-unconfigured")
    }

    func testThemeColorsAcrossLightDarkAndSystemModes() {
        let app = open("light")
        defer { app.terminate() }
        app.tabBars.buttons["我的"].tap()
        app.buttons["appearance-settings"].tap()
        let colors = ["resonance", "appleRed", "oceanBlue", "mintGreen", "dreamPurple", "sunsetOrange", "cherryPink", "auroraCyan", "graphiteGray"]
        for mode in ["light", "dark", "system"] {
            app.swipeDown(); app.swipeDown()
            let option = app.buttons["appearance-" + mode]
            XCTAssertTrue(option.waitForExistence(timeout: 5)); option.tap()
            XCTAssertEqual(option.value as? String, "已选中")
            for color in colors {
                let card = app.buttons["theme-" + color]
                for _ in 0..<3 { if card.isHittable { break }; app.swipeUp() }
                XCTAssertTrue(card.isHittable, "Theme card inaccessible: \(color) / \(mode)")
                card.tap()
                XCTAssertEqual(card.value as? String, "已选中")
                // Accessibility's transformed CGRect can return 43.9999847
                // for a 44pt circle. Tolerate < 1/300 of a physical pixel.
                XCTAssertGreaterThanOrEqual(card.frame.width, 44 - 0.001)
                XCTAssertGreaterThanOrEqual(card.frame.height, 44 - 0.001)
                XCTAssertLessThanOrEqual(card.frame.maxX, app.frame.maxX)
            }
            capture("appearance-nine-colors-" + mode)
        }
    }

    func testAppearancePersistsAfterRelaunchAndResetOnlyChangesAppearance() {
        let app = open("light")
        defer { app.terminate() }
        app.tabBars.buttons["我的"].tap(); app.buttons["appearance-settings"].tap()
        app.buttons["appearance-dark"].tap()
        app.buttons["theme-oceanBlue"].tap()
        app.terminate()
        // Remove command-line defaults: verify the values written to storage.
        app.launchArguments = ["--ui-testing", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        app.tabBars.buttons["我的"].tap(); app.buttons["appearance-settings"].tap()
        XCTAssertEqual(app.buttons["appearance-dark"].value as? String, "已选中")
        XCTAssertEqual(app.buttons["theme-oceanBlue"].value as? String, "已选中")
        capture("appearance-oceanBlue-persisted-dark")
        for _ in 0..<3 { if app.buttons["theme-restore"].isHittable { break }; app.swipeUp() }
        app.buttons["theme-restore"].tap()
        app.buttons["恢复外观默认值"].tap()
        app.swipeDown(); app.swipeDown()
        XCTAssertEqual(app.buttons["appearance-system"].value as? String, "已选中")
        XCTAssertEqual(app.buttons["theme-resonance"].value as? String, "已选中")
        app.tabBars.buttons["音乐库"].tap()
        XCTAssertTrue(app.buttons["本地音乐"].waitForExistence(timeout: 5))
        app.buttons["本地音乐"].tap()
        XCTAssertTrue(app.buttons["local:preview-firstlight:"].waitForExistence(timeout: 5))
        capture("appearance-restored-library-preserved")
    }

    func testForegroundKeepsExplicitLyricsAndColdLaunchRestoresTab() {
        let app = open("light", extra: ["--ui-restore-tab"])
        defer { app.terminate() }
        app.tabBars.buttons["音乐库"].tap()
        app.buttons["本地音乐"].tap()
        guard tapVisibleAccessory(app, id: "open-player") else { return }
        let lyrics = app.buttons["歌词"]
        XCTAssertTrue(lyrics.waitForExistence(timeout: 8))
        lyrics.tap()
        let timing = app.staticTexts["lyric-timing-mode"]
        XCTAssertTrue(timing.waitForExistence(timeout: 8))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(timing.waitForExistence(timeout: 8))
        XCTAssertTrue(lyrics.isSelected)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["音乐库"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.tabBars.buttons["音乐库"].isSelected)
        XCTAssertFalse(app.buttons["收起播放器"].exists)
        app.tabBars.buttons["我的"].tap()
        XCTAssertFalse(app.buttons["media-repair-settings"].exists)
        capture("navigation-cold-tab-restored")
    }
}
