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
        XCTAssertTrue(find(doc).exists)
        if tap(doc) {
            mark("filmstrip")
            print(app.debugDescription.prefix(7500))
            tap("page-2")
            drag("page-2","page-1")
            XCTAssertTrue(find("undo-pages").isEnabled, "Drag must change the order")
            XCTAssertTrue(find("page-1").isSelected, "The selected second page should now be first")
            tap("page-3")
            drag("page-3","page-bin")
            XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 3))
            if app.alerts.firstMatch.exists { tap("Да") }
            XCTAssertFalse(find("page-4").exists)
            tap("undo-pages")
            XCTAssertTrue(find("page-4").exists)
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
                _ = app.textFields.firstMatch.waitForExistence(timeout: 24)
                if app.alerts.firstMatch.exists { tap("OK") }
                if tap("ocr-export") { app.coordinate(withNormalizedOffset:CGVector(dx:0.15,dy:0.23)).tap();pause() }
                tap("Закрыть")
            }
            tap("library-home")
            if tap(doc) {
                tap("page-2")
                tap("toggle-pages")
                tap("toggle-pages")
                if tap("pdf-signature") {
                    let start = app.coordinate(withNormalizedOffset:CGVector(dx:0.23,dy:0.41))
                    start.press(forDuration:0.18,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.69,dy:0.35)))
                    pause()
                    tap("Отмена")
                }
                tap("library-home")
            }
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
