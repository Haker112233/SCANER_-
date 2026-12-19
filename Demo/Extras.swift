import XCTest

extension Tour {
    @MainActor
    func testTools() {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["--sample", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        func pause(_ s: Double = 1.0) { Thread.sleep(forTimeInterval: s) }
        func p(_ x: CGFloat,_ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        func point(_ x: CGFloat,_ y: CGFloat) {
            print("NPS-TOUR \(Date().timeIntervalSince1970) point-\(x)-\(y)")
            p(x,y).tap()
            pause()
        }
        @discardableResult
        func tap(_ key: String) -> Bool {
            let item = app.descendants(matching: .any).matching(identifier:key).firstMatch
            guard item.waitForExistence(timeout: 2), item.isHittable else { print("NPS-TOUR \(Date().timeIntervalSince1970) missing-\(key)");return false }
            print("NPS-TOUR \(Date().timeIntervalSince1970) tap-\(key) \(item.frame)")
            item.tap()
            pause(1.3)
            return true
        }
        let doc = "document-Атлас.pdf"
        _ = app.buttons[doc].waitForExistence(timeout:15)
        if tap("Настройки") { pause(1); tap("Готово") }
        if !app.buttons[doc].isHittable { app.terminate();app.launch();pause() }
        point(0.87,0.36)
        if !tap("Избранное") { point(0.1,0.7) }
        tap("Избранное")
        tap("Все")
        if !tap(doc) { app.terminate();app.launch();pause();tap(doc) }
        if tap("Экспорт") {
            if tap("Защитить PDF паролем") { pause(); tap("Отмена") }
            else { point(0.1,0.58) }
        }
        p(0.88,0.92).press(forDuration:0.1,thenDragTo:p(0.12,0.92),withVelocity:.fast,thenHoldForDuration:0.05)
        pause(1.6)
        if tap("pdf-magnifyingglass") {
            if app.textFields.firstMatch.exists {
                app.textFields.firstMatch.tap()
                app.textFields.firstMatch.typeText("2026")
                tap("Найти")
                pause(1.3)
            }
            tap("Закрыть")
        }
        if tap("pdf-signature") {
            let path: [(CGFloat,CGFloat)] = [(0.23,0.30),(0.37,0.21),(0.34,0.32),(0.52,0.24),(0.48,0.30),(0.58,0.26),(0.60,0.28),(0.77,0.25)]
            for (a,b) in zip(path,path.dropFirst()) {
                p(a.0,a.1).press(forDuration:0.05,thenDragTo:p(b.0,b.1),withVelocity:.fast,thenHoldForDuration:0)
            }
            if !tap("Поставить") { tap("Отмена") }
        }
        tap("toggle-pages")
        pause(1.5)
        tap("library-home")
        if tap("open-camera") {
            tap("HQ")
            tap("Чек")
            p(0.87,0.78).press(forDuration:0.1,thenDragTo:p(0.12,0.78),withVelocity:.fast,thenHoldForDuration:0.1)
            pause(2)
            tap("close-camera")
        }
        pause(1.4)
    }
}
