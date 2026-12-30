import XCTest

extension XCUIElement {
    /// Taps this field (a search field or any text field) and waits until it has keyboard focus, so
    /// typing never starts before the field can receive it. `offset` is where to tap, as a fraction of
    /// the field; without it, the field is tapped as a whole.
    ///
    /// Typing checks the same condition (`hasKeyboardFocus`) and fails at once without it. On a busy
    /// simulator the search bar can stay inactive after the tap (seen in CI: no focus and still at its
    /// resting position 1.5 s later), so the field is tapped once more when the focus does not come.
    @MainActor
    func tapAndWaitForKeyboardFocus(at offset: CGVector? = nil, file: StaticString = #filePath, line: UInt = #line) {
        tap(at: offset)
        if waitForKeyboardFocus(timeout: 5) {
            return
        }
        tap(at: offset)
        XCTAssertTrue(waitForKeyboardFocus(timeout: 10), "Field did not get keyboard focus", file: file, line: line)
    }

    /// Waits until this field holds `text`. On a busy simulator the field's value can lag behind the
    /// typed keys (seen in CI: "a" read right after typing "agach", which the screen then showed), so
    /// the value is checked only after it had the time to arrive. Returns whether it arrived; a lost
    /// key still shows as a wrong value in the check that follows.
    @MainActor
    @discardableResult
    func waitForValue(_ text: String, timeout: TimeInterval = 15) -> Bool {
        let holds = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", text), object: self)
        return XCTWaiter().wait(for: [holds], timeout: timeout) == .completed
    }

    /// Types `keys` and waits until this field holds `text` (the keys themselves, unless told otherwise),
    /// before a tap that depends on it. On a slow simulator `typeText` can return with keys still on their
    /// way: "Salvar" was tapped with only the "8" of "80" in the field, a weight the app refuses, and the "0"
    /// came later (run 51741300060, iOS 26.5).
    @MainActor
    func typeAndWait(_ keys: String, toHold text: String? = nil, timeout: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line) {
        typeText(keys)
        let expected = text ?? keys
        XCTAssertTrue(
            waitForValue(expected, timeout: timeout),
            "The field holds \(String(describing: value)), not \(expected)",
            file: file, line: line
        )
    }

    @MainActor
    private func tap(at offset: CGVector?) {
        if let offset {
            coordinate(withNormalizedOffset: offset).tap()
        } else {
            tap()
        }
    }

    @MainActor
    private func waitForKeyboardFocus(timeout: TimeInterval) -> Bool {
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == true"), object: self)
        return XCTWaiter().wait(for: [focused], timeout: timeout) == .completed
    }
}
