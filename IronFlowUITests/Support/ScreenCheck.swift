import XCTest

/// Goes through a screen from top to bottom and writes down what does not fit: something past a side of the screen, a
/// button of less than 44 points, and an end that stays under what is fixed at the bottom. With the keyboard open:
/// whether the field in use and the main button stay within reach. The test fails at its end with everything found, so
/// one run shows the whole list (`ScreenSizeUITests`). A text cut short is for whoever looks at the screenshots: the
/// system's own audit (`.textClipped`) gave nearly every text of the app as cut, whole ones included.
@MainActor
final class ScreenCheck {
    /// A piece of the screen, as one reading of the whole screen gives it.
    private struct Piece {
        let type: XCUIElement.ElementType
        let frame: CGRect
        let identifier: String
        let name: String
        /// Inside the main list or scrolling content.
        let scrolls: Bool
        /// Inside a row that scrolls sideways, where a piece past the side is only further along it.
        let isInSidewaysRow: Bool
    }

    private struct Reading {
        let screen: CGRect
        /// The main list or scrolling content in sight.
        let scroller: CGRect?
        let scrollerType: XCUIElement.ElementType
        let pieces: [Piece]
        /// Where what is fixed at the top ends: a title, a header or the navigation bar.
        let top: CGFloat
        /// Where what is fixed at the bottom starts: the buttons kept there, the tab bar or the keyboard.
        let bottom: CGFloat
        /// iOS 27 draws a sheet shorter than the screen a little smaller (0.957 on 375 points), with all it holds.
        let scale: CGFloat
    }

    private let test: XCTestCase
    private let app: XCUIApplication
    /// In the names of the screenshots, "" at the default text size.
    private let textSize: String
    /// The Duo's tests keep their own: open, the screenshot of the app comes on its side.
    private let keepsScreenshots: Bool
    private(set) var problems: [String] = []
    /// Where the last element looked for was, for the message when it stays out of reach.
    private(set) var whereItWas = "not on the screen"

    init(_ test: XCTestCase, of app: XCUIApplication, textSize: String, keepsScreenshots: Bool = true) {
        self.test = test
        self.app = app
        self.textSize = textSize
        self.keepsScreenshots = keepsScreenshots
    }

    /// Where the drags start: on the open iPhone Duo, those from the app itself follow its upright frame.
    private var window: XCUIElement {
        app.windows.firstMatch
    }

    private func note(_ screen: String, _ problem: String) {
        let line = "\(screen): \(problem)"
        guard !problems.contains(line) else { return }
        problems.append(line)
    }

    // MARK: - Reading the screen

    /// A touch this far from the end of a field of several lines is on the last one.
    private static let fromTheEnd: CGFloat = 12
    private static let bars: Set<XCUIElement.ElementType> = [.navigationBar, .tabBar, .toolbar, .keyboard, .statusBar]
    private static let scrollers: Set<XCUIElement.ElementType> = [.scrollView, .collectionView, .table]
    private static let controls: Set<XCUIElement.ElementType> = [.button, .switch, .textField, .searchField]
    /// The system's handle at the top of a sheet, 100 points wide when the sheet is not drawn smaller.
    private static let sheetHandles: Set<String> = ["Capturador de Folhas", "Sheet Grabber"]
    /// The system's own compact date picker, 34 points tall.
    private static let datePickers: Set<String> = ["Seletor de Data", "Date Picker"]
    /// Seven days in a row on 375 points: 43 of width each, the whole of their column.
    private static let columnsOfTheWeek: Set<String> = ["home.week.day", "home.week.today"]

    private func read() throws -> Reading {
        let root = try app.snapshot()
        // The app's window: on the open iPhone Duo the frame of the app itself stays upright, and beside another app it
        // stays the whole screen.
        let screen = root.children.first { $0.elementType == .window }?.frame ?? root.frame
        var scale: CGFloat = 1
        var scroller: CGRect?
        var scrollerType = XCUIElement.ElementType.scrollView
        var pieces: [Piece] = []
        var fixedTops: [CGFloat] = [screen.maxY]
        var fixedEnds: [CGFloat] = [screen.minY]
        var hasKeyboard = false

        func walk(_ node: any XCUIElementSnapshot, scrolls: Bool, sideways: Bool) {
            let frame = node.frame
            if Self.bars.contains(node.elementType) {
                if node.elementType == .keyboard {
                    hasKeyboard = true
                }
                if node.elementType == .tabBar || node.elementType == .keyboard, frame.height > 0, frame.minY < screen.maxY {
                    fixedTops.append(frame.minY)
                }
                if node.elementType == .navigationBar, frame.maxY < screen.midY {
                    fixedEnds.append(frame.maxY)
                }
                return
            }
            var scrolls = scrolls
            var sideways = sideways
            if Self.scrollers.contains(node.elementType) {
                if frame.height > 100 {
                    scrolls = true
                    scroller = frame.intersection(screen)
                    scrollerType = node.elementType
                } else {
                    sideways = true
                }
            }
            if node.elementType == .button, Self.sheetHandles.contains(node.label) {
                scale = min(1, frame.width / 100)
                return
            }
            if node.elementType == .datePicker || Self.datePickers.contains(node.label) {
                return
            }
            let isPiece = Self.controls.contains(node.elementType) || node.elementType == .staticText
            if isPiece, frame.width > 0, frame.height > 0 {
                let name = node.identifier.isEmpty ? "“\(node.label.prefix(60))”" : "\(node.identifier) “\(node.label.prefix(40))”"
                pieces.append(Piece(type: node.elementType, frame: frame, identifier: node.identifier, name: name, scrolls: scrolls, isInSidewaysRow: sideways))
            }
            for child in node.children {
                walk(child, scrolls: scrolls, sideways: sideways)
            }
        }
        walk(root, scrolls: false, sideways: false)
        // The keyboard's OK, in a bar of the system, is over the content too: a tap on what is behind it closes the keyboard.
        let ok = app.buttons["OK"]
        if hasKeyboard, ok.exists {
            fixedTops.append(ok.frame.minY)
        }
        // What does not scroll is fixed at the top or at the bottom, by the half it is in of what is left in sight.
        let start = scroller?.minY ?? screen.minY
        let middle = (start + min(scroller?.maxY ?? screen.maxY, fixedTops.min() ?? screen.maxY)) / 2
        let fixed = pieces.filter { !$0.scrolls }.map(\.frame)
        fixedTops += fixed.filter { $0.minY > middle }.map(\.minY)
        fixedEnds += fixed.filter { $0.maxY < middle }.map(\.maxY)
        return Reading(screen: screen, scroller: scroller, scrollerType: scrollerType, pieces: pieces, top: fixedEnds.max() ?? screen.minY, bottom: fixedTops.min() ?? screen.maxY, scale: scale)
    }

    /// Drags the main content by most of what is in sight, from its left margin, where no row answers a drag, and between
    /// what is fixed at the top and at the bottom, where a drag moves nothing.
    private func drag(_ reading: Reading, up: Bool, by share: CGFloat = 0.55) {
        guard let area = reading.scroller else { return }
        let top = max(area.minY, reading.top)
        let height = min(area.maxY, reading.bottom) - top
        guard height > 60 else { return }
        // Beside another app, the open iPhone Duo has its tabs on the left, over the margin: there, just before the content.
        let content = reading.pieces.filter { $0.scrolls && !$0.isInSidewaysRow }.map(\.frame.minX).min() ?? area.minX
        let x = content > area.minX + 60 ? content - 10 : area.minX + 6
        let low = top + height * (0.5 + share / 2)
        let high = top + height * (0.5 - share / 2)
        let origin = window.coordinate(withNormalizedOffset: .zero)
        func point(_ y: CGFloat) -> XCUICoordinate {
            origin.withOffset(CGVector(dx: x - reading.screen.minX, dy: y - reading.screen.minY))
        }
        point(up ? low : high).press(forDuration: 0.05, thenDragTo: point(up ? high : low), withVelocity: .default, thenHoldForDuration: 0.15)
    }

    // MARK: - Looking

    /// The screenshot of a screen: "190-tela-peso-teclado-letra-maior". Not on the iPhone 17, where the other tests
    /// already keep the one of each screen.
    private func attach(_ name: String) {
        guard keepsScreenshots, Int(app.frame.width.rounded()) != 402 else { return }
        test.attachScreenshot(named: "190-tela-\(name)\(textSize)", of: app)
    }

    /// Looks at the screen now open, from where it is down to its end, with a screenshot of its start and its end.
    func look(at screen: String) throws {
        var last: Reading?
        var stillAt = 0
        for page in 0..<40 {
            let reading = try read()
            // Nothing moved in two drags in a row (one alone can be lost): the end.
            if let last, last.pieces.map(\.frame) == reading.pieces.map(\.frame) {
                stillAt += 1
                if stillAt == 2 {
                    checkTheEnd(of: screen, reading)
                    if page > 2 {
                        attach("\(screen)-fim")
                    }
                    return
                }
                drag(reading, up: true)
                continue
            }
            stillAt = 0
            if page == 0 {
                attach(screen)
            }
            check(screen, reading)
            guard reading.scroller != nil else {
                checkTheEnd(of: screen, reading)
                return
            }
            last = reading
            if page < 6 {
                drag(reading, up: true)
            } else {
                // A long list, like the one of the exercises: its rows are all alike, so on to its end.
                for _ in 0..<3 {
                    window.swipeUp(velocity: 5000)
                }
            }
        }
        note(screen, "não chegou ao fim em 40 passos")
    }

    private func check(_ screen: String, _ reading: Reading) {
        for piece in reading.pieces {
            let frame = piece.frame
            if !piece.isInSidewaysRow, frame.minX < reading.screen.minX - 1 || frame.maxX > reading.screen.maxX + 1 {
                note(screen, "\(piece.name) passa da lateral: \(Self.text(frame))")
            }
            // The system's own switch is 28 points tall.
            let leastWidth: CGFloat = Self.columnsOfTheWeek.contains(piece.identifier) ? 43 : 44
            if piece.type == .button, frame.width < leastWidth * reading.scale - 0.5 || frame.height < 44 * reading.scale - 0.5 {
                note(screen, "\(piece.name) tem \(Self.number(frame.width / reading.scale)) × \(Self.number(frame.height / reading.scale))")
            }
        }
    }

    /// Scrolled to the end, the last piece is above what is fixed at the bottom.
    private func checkTheEnd(of screen: String, _ reading: Reading) {
        guard let last = reading.pieces.filter({ $0.scrolls && !$0.isInSidewaysRow }).max(by: { $0.frame.maxY < $1.frame.maxY }) else { return }
        if last.frame.maxY > reading.bottom + 1, isInFront(reading) {
            note(screen, "o fim fica coberto: \(last.name) até \(Self.number(last.frame.maxY)), o que é fixo começa em \(Self.number(reading.bottom))")
        }
    }

    /// Whether the content read is of the screen in front: iOS 26 also gives the list behind a sheet that opens over a
    /// screen of its own (the workout under way, the picker), and nothing there answers a touch.
    private func isInFront(_ reading: Reading) -> Bool {
        guard let area = reading.scroller else { return true }
        let scrollers = app.descendants(matching: reading.scrollerType).allElementsBoundByIndex
        return scrollers.last { Self.isSame($0.frame.intersection(reading.screen), area) }?.isHittable ?? true
    }

    // MARK: - Going around

    /// Brings `element` into reach, wherever in the content it is: its middle, or its last line with `atTheEnd`.
    @discardableResult
    func reach(_ element: XCUIElement, atTheEnd: Bool = false) throws -> Bool {
        for step in 0..<24 {
            let before = element.exists ? element.frame : nil
            let reading = try read()
            guard element.exists, !element.frame.isNull else {
                // A row of a list out of sight is not there, or is there with no place: first up to the start, then
                // down to the end. A long list on a whole screen goes up faster; on a sheet a fast one could close it.
                if step < 8, reading.scroller?.minY == reading.screen.minY {
                    for _ in 0..<3 {
                        window.swipeDown(velocity: 5000)
                    }
                } else {
                    drag(reading, up: step >= 8)
                }
                continue
            }
            let frame = element.frame
            // Still moving, as a list does once the keyboard closes: the reading is from before. Taken for a fixed one,
            // an element of the list under the header would be tapped there, and the header would get the tap.
            guard frame == before else { continue }
            whereItWas = "at \(frame), in sight from \(reading.top) to \(reading.bottom)"
            let middle = CGPoint(x: frame.midX, y: atTheEnd ? frame.maxY - Self.fromTheEnd : frame.midY)
            let isFixed = !(reading.pieces.contains { $0.scrolls && Self.isSame($0.frame, frame) })
            if element.isHittable, isFixed || (middle.y > reading.top && middle.y < reading.bottom) {
                return true
            }
            let area = reading.scroller ?? reading.screen
            drag(reading, up: middle.y > area.midY, by: 0.4)
        }
        return false
    }

    /// Taps `element`, brought into reach first, and waits for `shown`.
    func open(_ element: XCUIElement, showing shown: XCUIElement, _ screen: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertTrue(try reach(element), "\(screen): \(element) out of reach", file: file, line: line)
        test.tap(element, in: app, until: { shown.exists }, "\(screen) did not open", file: file, line: line)
        _ = test.waitUntilSettled(shown, timeout: 5)
    }

    /// Taps `button`, brought into reach first, and waits until `gone` (the button itself, when not given) has left.
    func close(_ button: XCUIElement, leaving gone: XCUIElement? = nil, _ screen: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let gone = gone ?? button
        guard try reach(button) else {
            XCTFail("\(screen): \(button) out of reach", file: file, line: line)
            return
        }
        test.tap(button, in: app, until: { !gone.exists }, "\(screen) did not close", file: file, line: line)
    }

    // MARK: - The keyboard

    /// Opens the keyboard in `field` and checks that the field stays whole above it (and above its OK) and that `main`,
    /// the main button, can still be reached. Keeps how much of the list is left in sight.
    ///
    /// The field of a note, of many lines at the largest text size, is tapped `atTheEnd`: the system keeps in sight the
    /// line being typed, and the others may stay under the keyboard.
    func lookAtTheKeyboard(of screen: String, in field: XCUIElement, atTheEnd: Bool = false, whole: Bool = false, main: XCUIElement?, file: StaticString = #filePath, line: UInt = #line) throws {
        let keyboard = app.keyboards.firstMatch
        if !keyboard.exists {
            XCTAssertTrue(try reach(field, atTheEnd: atTheEnd), "\(screen): no field", file: file, line: line)
            if atTheEnd {
                field.tapAndWaitForKeyboardFocus(at: CGVector(dx: 0.9, dy: 1 - Self.fromTheEnd / field.frame.height), file: file, line: line)
            } else {
                test.tap(field, in: app, until: { keyboard.exists }, "\(screen): the keyboard did not open", file: file, line: line)
            }
        }
        test.dismissKeyboardIntroductionIfShown(in: app)
        let focused = app.descendants(matching: field.elementType).matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        guard focused.waitForExistence(timeout: 10), test.waitUntilSettled(focused) else {
            note(screen, "com o teclado aberto, o campo em uso não fica ao alcance")
            attach("\(screen)-teclado")
            return
        }
        let ok = app.buttons["OK"]
        let top = min(keyboard.frame.minY, ok.exists ? ok.frame.minY : .infinity)
        let inUse = focused.frame
        if inUse.maxY > top {
            note(screen, "o teclado cobre o campo em uso: campo até \(Self.number(inUse.maxY)), teclado em \(Self.number(top))")
        }
        attach("\(screen)-teclado")
        if let main, main.exists {
            test.recordMeasurement(
                "Medição: \(screen), o campo com o teclado aberto\(textSize)",
                "campo de \(Self.number(inUse.minY)) a \(Self.number(inUse.maxY)), botão principal em \(Self.number(main.frame.minY)), teclado em \(Self.number(top))"
            )
        }
        let reading = try read()
        if let area = reading.scroller {
            test.recordMeasurement(
                "Medição: \(screen) com o teclado aberto\(textSize)",
                "conteúdo à vista de \(Self.number(area.minY)) a \(Self.number(min(area.maxY, top))) (\(Self.number(min(area.maxY, top) - area.minY)) de \(Self.number(reading.screen.height)))"
            )
        }
        if whole {
            let start = reading.scroller?.minY ?? reading.screen.minY
            let end = min(top, main.map { $0.exists ? $0.frame.minY : top } ?? top)
            if inUse.minY < start - 1 || inUse.maxY > end + 1 {
                note(screen, "com o teclado aberto, o campo não aparece inteiro: de \(Self.number(inUse.minY)) a \(Self.number(inUse.maxY)), à vista de \(Self.number(start)) a \(Self.number(end))")
            }
        }
        if let main, !(try reach(main)) {
            note(screen, "com o teclado aberto, o botão principal não fica ao alcance")
        }
    }

    // MARK: - The end

    /// Fails with everything found.
    func finish(_ area: String, file: StaticString = #filePath, line: UInt = #line) {
        let size = "\(Self.number(window.frame.width)) × \(Self.number(window.frame.height))"
        test.recordMeasurement("Medição: telas de \(area) em \(size)\(textSize)", problems.isEmpty ? "tudo no lugar" : problems.joined(separator: "\n"))
        XCTAssertTrue(problems.isEmpty, "\(area) em \(size)\(textSize):\n" + problems.joined(separator: "\n"), file: file, line: line)
    }

    /// The same place read twice: at scale 3, the thirds of a point come rounded differently in the reading of the whole
    /// screen and in that of one element.
    private static func isSame(_ one: CGRect, _ other: CGRect) -> Bool {
        abs(one.minX - other.minX) < 0.5 && abs(one.minY - other.minY) < 0.5
            && abs(one.width - other.width) < 0.5 && abs(one.height - other.height) < 0.5
    }

    private static func number(_ value: CGFloat) -> String {
        value == value.rounded() ? "\(Int(value))" : String(format: "%.1f", value)
    }

    private static func text(_ frame: CGRect) -> String {
        "de \(number(frame.minX)) a \(number(frame.maxX))"
    }
}

extension XCTestCase {
    /// Scrolls `element` out from under what is fixed over the content (a header, the buttons of a sheet, the keyboard).
    /// There `isHittable` still says yes, and the tap lands on what is fixed.
    @MainActor
    func bringIntoReach(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws {
        let check = ScreenCheck(self, of: app, textSize: "", keepsScreenshots: false)
        XCTAssertTrue(try check.reach(element), "\(element) out of reach: \(check.whereItWas)", file: file, line: line)
    }
}
