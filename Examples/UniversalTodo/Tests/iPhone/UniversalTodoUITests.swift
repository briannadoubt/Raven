import XCTest

final class UniversalTodoUITests: XCTestCase {
    @MainActor
    func testSharedViewIdentityFocusAndNavigation() {
        let app = XCUIApplication()
        app.launch()
        let row = app.buttons["todo-mark-1"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        app.buttons["todo-reverse"].tap()
        XCTAssertEqual(row.label, "Done")
        XCTAssertEqual(app.buttons["todo-mark-3"].label, "Mark done")
        app.buttons["todo-focus"].tap()
        app.textFields["todo-editor"].typeText("Native proof")
        app.buttons["todo-add"].tap()
        app.buttons["todo-open-4"].tap()
        let title = app.staticTexts["todo-detail-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Native proof")
        app.buttons["todo-rename"].tap()
        XCTAssertEqual(title.label, "Native proof ✓")
        app.buttons["todo-back"].tap()
        XCTAssertEqual(app.buttons["todo-open-4"].label, "Native proof ✓")
    }
}
