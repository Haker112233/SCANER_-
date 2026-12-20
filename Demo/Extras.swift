import XCTest

extension Tour {
    @MainActor
    func testFieldReport() {
        let app = XCUIApplication()
        app.launchArguments = ["--field-report", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        func pause(_ t:Double = 1.6) { Thread.sleep(forTimeInterval:t) }
        func item(_ key:String) -> XCUIElement {
            app.descendants(matching:.any).matching(identifier:key).firstMatch
        }
        func tap(_ key:String) {
            let button = item(key)
            guard button.waitForExistence(timeout:30) else { print("missing " + key); return }
            print("NPS-TOUR \(Date().timeIntervalSince1970) " + key)
            button.tap()
            pause()
        }
        func move(_ source:String, _ target:String) {
            let center = CGVector(dx:0.5,dy:0.5)
            item(source).coordinate(withNormalizedOffset:center).press(forDuration:0.85,thenDragTo:item(target).coordinate(withNormalizedOffset:center),withVelocity:XCUIGestureVelocity(rawValue:120),thenHoldForDuration:0.4)
            pause()
        }
        tap("open-camera")
        for page in 1...3 {
            let status = "Страница \(page) из \(page)"
            let label = app.staticTexts[status].firstMatch
            guard label.waitForExistence(timeout:180) else {
                XCTFail("Review did not reach " + status)
                return
            }
            let key = page == 3 ? "Сохранить PDF" : "Продолжить"
            let button = item(key)
            guard button.waitForExistence(timeout:40), button.wait(for: \.isEnabled, toEqual: true, timeout:90) else {
                XCTFail("Not ready for " + key)
                return
            }
            pause(2.8)
            tap(key)
        }
        guard item("page-3").waitForExistence(timeout:210) else { XCTFail("Three-page capture was not saved"); return }
        pause(3)
        tap("page-2")
        move("page-2","page-1")
        tap("page-3")
        tap("pdf-rotate.right")
        pause(0.9)
        move("page-3","page-bin")
        tap("Да")
        tap("page-1")
        tap("ocr")
        _ = item("Закрыть").waitForExistence(timeout:120)
        pause(6)
        tap("Закрыть")
        let rename = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Переименовать документ")).firstMatch
        if rename.waitForExistence(timeout:3) { rename.tap() }
        else { app.coordinate(withNormalizedOffset:CGVector(dx:0.49,dy:0.096)).tap() }
        pause()
        let field = app.textFields.firstMatch
        if field.waitForExistence(timeout:5) {
            field.tap()
            field.typeKey("a", modifierFlags: .command)
            pause(0.6)
            for label in ["Continue", "Продолжить"] {
                let intro = app.keyboards.buttons[label].firstMatch
                if intro.exists && intro.isHittable { intro.tap(); pause(0.8); break }
            }
            field.typeKey("v", modifierFlags: .command)
            pause()
            print("NPS-TOUR \(Date().timeIntervalSince1970) new name \(field.value ?? "-")")
            tap("Сохранить")
        }
        pause(3)
        tap("library-home")
        pause(2)
        tap("Отправить")
        pause(7)
    }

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
