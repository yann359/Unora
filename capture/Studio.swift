    func testStudio() {
        let app = open("dark", emptyPlayer: true, extra: ["--ui-word-lyrics"])
        func wait(_ t:Double) { Thread.sleep(forTimeInterval:t) }
        func tab(_ name:String) { app.tabBars.buttons[name].tap(); wait(1) }
        func hit(_ name:String) {
            let b = app.buttons[name].firstMatch
            if b.waitForExistence(timeout: 3) && b.isHittable { b.tap() }
        }
        wait(5)
        capture("homepage")
        let root = app.coordinate(withNormalizedOffset: .zero)
        func pt(_ x:CGFloat, _ y:CGFloat) -> XCUICoordinate {
            root.withOffset(CGVector(dx:x*app.frame.width, dy:y*app.frame.height))
        }
        pt(0.83,0.50).press(forDuration:0.12,thenDragTo:pt(0.18,0.50))
        wait(1)
        pt(0.5,0.285).tap()
        wait(2)
        capture("playlist")
        tab("搜索")
        hit("音源"); wait(2); capture("sources")
        hit("完成"); wait(0.6)
        let f=app.searchFields.firstMatch
        if !f.exists { app.swipeDown() }
        if f.waitForExistence(timeout:3) {
            f.tap()
            f.typeText("Unora\n")
            wait(1.4)
        }
        capture("results")
        hit("search-song-0")
        if !app.buttons["open-player"].waitForExistence(timeout:3) {
            tab("音乐库"); hit("本地音乐"); hit("local:studio0:")
        }
        wait(0.65)
        guard tapVisibleAccessory(app,id:"open-player") else {return}
        wait(2.1)
        hit("歌词")
        wait(10.6)
        capture("lyrics")
        hit("歌词"); wait(1.1)
        hit("下一首"); wait(2.0)
        hit("收藏当前歌曲"); wait(1.1)
        hit("收起播放器"); wait(1)
        tab("音乐库"); wait(2)
        capture("library")
        tab("我的"); hit("appearance-settings"); wait(2)
        capture("settings")
        hit("appearance-light"); wait(2)
        hit("appearance-dark"); wait(1)
        tab("发现"); wait(1)
        XCUIDevice.shared.press(.home); wait(2)
        let screen = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let a = screen.coordinate(withNormalizedOffset: CGVector(dx:0.51, dy:0.012))
        a.press(forDuration:0.12,thenDragTo:screen.coordinate(withNormalizedOffset: CGVector(dx:0.48,dy:0.87)))
        wait(3)
        capture("system")
        app.activate(); wait(2)
        pt(0.93,0.012).press(forDuration:0.12,thenDragTo:pt(0.85,0.83))
        wait(2.5)
        capture("control")
    }


