import XCTest

final class Tour: XCTestCase {
    @MainActor
    func testRealScreens() {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["--sample", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
        func pause(_ seconds: Double = 0.85) { Thread.sleep(forTimeInterval: seconds) }
        func mark(_ text: String) {
            print("NPS-TOUR \(Date().timeIntervalSince1970) \(text)")
        }
        func find(_ name: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: name).firstMatch
        }
        @discardableResult
        func tap(_ name: String, _ delay: Double = 0.95) -> Bool {
            let item = find(name)
            guard item.waitForExistence(timeout: 2), item.isHittable else { mark("missing-"+name); return false }
            mark("tap-\(name) \(item.frame)")
            item.tap()
            pause(delay)
            return true
        }
        func drag(_ source: String, _ target: String) {
            let a = find(source), b = find(target)
            guard a.exists,b.exists else { mark("missing-drag-\(source)-\(target)"); return }
            mark("drag-\(source)-\(target) \(a.frame) \(b.frame)")
            a.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).press(forDuration: 0.9, thenDragTo:b.coordinate(withNormalizedOffset:CGVector(dx:0.56,dy:0.54)), withVelocity: XCUIGestureVelocity(rawValue: 130), thenHoldForDuration:0.65)
            pause(1.2)
        }
        let doc = "document-Атлас.pdf"
        _ = find(doc).waitForExistence(timeout: 10)
        mark("library \(app.frame)")
        pause(1.2)
        if tap(doc) {
            mark("filmstrip")
            print(app.debugDescription.prefix(7500))
            tap("page-2")
            drag("page-2","page-1")
            if find("undo-pages").exists && !find("undo-pages").isEnabled { tap("page-back") }
            tap("page-3")
            drag("page-3","page-bin")
            if !app.alerts.firstMatch.exists { tap("delete-current") }
            if app.alerts.firstMatch.exists { tap("Да") }
            if find("undo-pages").exists && find("undo-pages").isEnabled { tap("undo-pages") }
            tap("page-1")
            tap("pdf-rotate.right")
            tap("pdf-rotate.left")
            if tap("pdf-crop.rotate") {
                tap("edit-slider.horizontal.3")
                tap("Ч/Б",1.3)
                tap("edit-eraser")
                tap("Отмена")
            }
            if tap("ocr",1.4) {
                tap("Таблица",3.4)
                if app.alerts.firstMatch.exists { tap("OK") }
                if tap("Экспорт") { app.coordinate(withNormalizedOffset:CGVector(dx:0.15,dy:0.23)).tap();pause() }
                tap("Закрыть")
            }
            tap("library-home")
        }
        if !find("open-camera").exists { app.terminate(); app.launch();pause() }
        if tap("open-camera") {
            tap("lens-28")
            tap("lens-35")
            tap("lens-2×")
            tap("lens-1×")
            tap("Книга")
            tap("close-camera")
        }
        if tap("cloud",1.6) {
            app.swipeUp()
            pause(1.0)
            tap("Готово")
        }
        mark("end")
        pause()
    }
}
