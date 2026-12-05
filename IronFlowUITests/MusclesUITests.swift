import XCTest

/// Músculos à mostra (Ajustar o treino na hora, parte 1): on the Exercícios tab and in the exercise picker,
/// the group chips wrap in lines with every muscle in view, from the screen's margin, 6 points apart and
/// 12 between the capsules of two lines, each answering on 44 points without taking the next line's; the
/// equipment stays in one row that scrolls sideways. These tests also run on the iPhone 13 mini (375 pt)
/// and the iPhone 16 Plus (430 pt), in the CI job of the screen widths: their screenshots carry the width
/// in the name there.
final class MusclesUITests: IronFlowUITestCase {
    /// The screenshot's name, with the screen's width after it away from the iPhone 17 (402 pt).
    @MainActor
    private func screenshotName(_ name: String, in app: XCUIApplication) -> String {
        let width = Int(app.frame.width.rounded())
        return width == 402 ? name : "\(name)-\(width)"
    }

    /// Checks the group chips of the list with `prefix` ("exercises", "picker"): every one in view, in
    /// lines from the margin, and the equipment in one row.
    @MainActor
    private func checkMusclesInView(prefix: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        // The first test on a simulator just created (the job of the screen widths) can take long for each
        // query: one query of the chips took 54 s in CI (run 47487451159, 375 pt), so up to 90 s for the
        // chips to be shown and stay in place. Nothing waits once they are.
        let all = app.buttons["\(prefix).filter.all"]
        XCTAssertTrue(all.waitForExistence(timeout: 90), "No Todos", file: file, line: line)
        XCTAssertTrue(waitUntilSettled(all, timeout: 90), "The chips did not settle", file: file, line: line)
        let chips = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "\(prefix).filter."))
            .allElementsBoundByIndex
        XCTAssertGreaterThan(chips.count, 10, "Not every group is offered", file: file, line: line)
        XCTAssertEqual(chips.first?.identifier, "\(prefix).filter.all", "Todos is not first", file: file, line: line)

        let width = app.frame.width
        let margin: CGFloat = 16
        var lines: [[CGRect]] = []
        for chip in chips {
            let frame = chip.frame
            XCTAssertTrue(chip.isHittable, "\(chip.identifier) is not in view", file: file, line: line)
            XCTAssertEqual(frame.height, 44, accuracy: 0.5, "\(chip.identifier) does not answer on 44 points", file: file, line: line)
            XCTAssertGreaterThanOrEqual(frame.minX, margin - 0.5, "\(chip.identifier) starts before the margin", file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxX, width - margin + 0.5, "\(chip.identifier) goes past the margin", file: file, line: line)
            if let last = lines.last?.last, abs(last.minY - frame.minY) < 1 {
                lines[lines.count - 1].append(frame)
            } else {
                lines.append([frame])
            }
        }
        XCTAssertGreaterThan(lines.count, 1, "The groups are in one line", file: file, line: line)
        var gaps: [String] = []
        for (index, chipsOfLine) in lines.enumerated() {
            XCTAssertEqual(chipsOfLine[0].minX, margin, accuracy: 0.5, "Line \(index + 1) does not start at the margin", file: file, line: line)
            for (previous, next) in zip(chipsOfLine, chipsOfLine.dropFirst()) {
                XCTAssertEqual(next.minX - previous.maxX, 6, accuracy: 0.5, "Chips of line \(index + 1) are not 6 apart", file: file, line: line)
            }
            if index > 0 {
                // The touch areas meet; the capsules, 32 points high in them, are 12 apart.
                let gap = chipsOfLine[0].minY - lines[index - 1][0].maxY
                gaps.append(String(format: "%.1f", gap))
                XCTAssertEqual(gap, 0, accuracy: 0.5, "The touch areas of lines \(index) and \(index + 1) overlap or are apart", file: file, line: line)
            }
        }
        // Where the search starts tells the top safe area of the screen, for the prototype's reference.
        let search = app.textFields["\(prefix).search"]
        recordMeasurement(
            "Medição: grupos de \(prefix) em \(Int(width)) pt",
            "\(chips.count) grupos em \(lines.count) linhas; entre as linhas (toque) \(gaps.joined(separator: ", ")) pt; "
                + "busca em y \(String(format: "%.1f", search.frame.minY)), Todos em y \(String(format: "%.1f", chips[0].frame.minY + 6))"
        )

        // The equipment, in one row that scrolls sideways.
        let equipment = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "\(prefix).equipment."))
            .allElementsBoundByIndex
        XCTAssertGreaterThan(equipment.count, 1, "No equipment", file: file, line: line)
        let rowY = equipment[0].frame.minY
        XCTAssertTrue(equipment.allSatisfy { abs($0.frame.minY - rowY) < 1 }, "The equipment is not in one row", file: file, line: line)
        // 8 between the capsules of the groups (32 high) and those of the equipment (30); their touch areas
        // reach into the 8.
        if let lastLine = lines.last?.first {
            XCTAssertEqual(equipment[0].frame.midY - lastLine.midY, 16 + 8 + 15, accuracy: 0.5, "The equipment is not 8 below the groups", file: file, line: line)
        }
    }

    @MainActor
    func testExercisesTabShowsEveryMuscle() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios")
        checkMusclesInView(prefix: "exercises", in: app)
        attachScreenshot(named: screenshotName("143-exercises-muscles", in: app), of: app)

        // A group chosen; the chips scroll with the list.
        let chest = app.buttons["exercises.filter.chest"]
        tapFilter(chest, changing: element("exercises.count", in: app))
        XCTAssertTrue(waitForLabel(of: element("exercises.count", in: app), toBe: "9 exercícios"), "Chest not chosen")
        XCTAssertTrue(chest.isSelected, "Peito not chosen")
        attachScreenshot(named: screenshotName("144-exercises-muscles-chest", in: app), of: app)
        // A short drag on the list, held at its end: the chips go up with it and stay on the screen.
        let all = app.buttons["exercises.filter.all"]
        let top = all.frame.minY
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -100)), withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(waitUntilSettled(all), "The list did not settle")
        XCTAssertLessThan(all.frame.minY, top - 50, "The chips did not scroll with the list")
    }

    @MainActor
    func testPickerShowsEveryMuscle() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios")
        let build = app.buttons["exercises.build"]
        XCTAssertTrue(build.waitForExistence(timeout: 10), "No Montar treino")
        build.tap()
        XCTAssertTrue(app.textFields["picker.search"].waitForExistence(timeout: 10), "The picker did not open")
        checkMusclesInView(prefix: "picker", in: app)
        attachScreenshot(named: screenshotName("145-picker-muscles", in: app), of: app)

        let chest = app.buttons["picker.filter.chest"]
        chest.tap()
        let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: chest)
        if XCTWaiter().wait(for: [chosen], timeout: 5) != .completed, !chest.isSelected {
            chest.tap()
        }
        XCTAssertTrue(chest.isSelected, "Peito not chosen")
        // The first of the chest, in view on every screen width.
        XCTAssertTrue(pickerCard("Crucifixo", in: app).waitForExistence(timeout: 10), "The chest exercises are not shown")
        XCTAssertFalse(pickerCard("Rosca Direta", in: app).exists, "Exercises of other groups are shown")
        attachScreenshot(named: screenshotName("146-picker-muscles-chest", in: app), of: app)
    }
}
