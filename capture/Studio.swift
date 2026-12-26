    func testStudio() {
        let app = open("dark", emptyPlayer: true, extra: ["--ui-word-lyrics"])
        func wait(_ t:Double) { Thread.sleep(forTimeInterval:t) }
        func tab(_ name:String) { app.tabBars.buttons[name].tap(); wait(1) }
        func hit(_ name:String) {
            let b = app.buttons[name].firstMatch
            if b.waitForExistence(timeout: 3) && b.isHittable { b.tap() }
        }
        func pt(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: CGVector(dx:x,dy:y))
        }
        wait(7)
        tab("音乐库")
        hit("本地音乐")
        wait(2)
        hit("local:studio0:")
        wait(0.6)
        guard tapVisibleAccessory(app,id:"open-player") else {return}
        wait(1.3)
        hit("歌词")
        wait(12)
        hit("歌词"); wait(1)
        hit("下一首"); wait(1.3)
        hit("收藏当前歌曲"); wait(0.8)
        hit("收起播放器"); wait(1)
        XCUIDevice.shared.press(.home); wait(2)
        let screen = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let a = screen.coordinate(withNormalizedOffset: CGVector(dx:0.51, dy:0.013))
        a.press(forDuration:0.12,thenDragTo:screen.coordinate(withNormalizedOffset: CGVector(dx:0.48,dy:0.90)))
        wait(3)
        capture("system")
        app.activate(); wait(2)
        pt(0.94,0.011).press(forDuration:0.12,thenDragTo:pt(0.84,0.84))
        wait(3)
        capture("control")
        app.activate(); wait(2)
    }

