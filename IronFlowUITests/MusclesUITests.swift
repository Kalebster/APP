import XCTest

/// Músculos à mostra (Ajustar o treino na hora, parte 1) and the regions (parte 2): on the Exercícios tab
/// and in the exercise picker, the first line of the group chips ("Todos", "Meus", the regions and "Corpo
/// inteiro") wraps in lines from the screen's margin, 6 points apart and 12 between the capsules of two
/// lines, each answering on 44 points without taking the next line's; a region opens, 12 points below, the
/// box of its muscles, laid out the same way 9 points inside it. The equipment stays in one row that
/// scrolls sideways. These tests also run on the iPhone 13 mini (375 pt) and the iPhone 16 Plus (430 pt),
/// in the CI job of the screen widths: their screenshots carry the width in the name there.
///
/// The two exercises of the user's own of the prototype are in the data, so "Meus" is shown, as in the model.
final class MusclesUITests: IronFlowUITestCase {
    private let seed = [
        "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack",
        "own-exercise:Agachamento Pêndulo:quadriceps:machine:lever:quadriceps:glutes|adductors",
    ]
    private let legs = ["quadriceps", "hamstrings", "glutes", "adductors", "calves"]

    /// The screenshot's name, with the screen's width after it away from the iPhone 17 (402 pt).
    @MainActor
    private func screenshotName(_ name: String, in app: XCUIApplication) -> String {
        let width = Int(app.frame.width.rounded())
        return width == 402 ? name : "\(name)-\(width)"
    }

    /// Checks the first line of the group chips of the list with `prefix` ("exercises", "picker"), with no
    /// region open: every chip in view, in lines from the margin, and the equipment in one row.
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
        // Todos, Meus, the 4 regions and Corpo inteiro; no muscle of a region.
        XCTAssertEqual(
            chips.map(\.identifier),
            ["all", "mine", "region.trunk", "region.back", "region.arms", "region.legs", "fullBody"].map { "\(prefix).filter.\($0)" },
            "The first line", file: file, line: line
        )

        let width = app.frame.width
        let margin: CGFloat = 16
        let lines = checkLines(of: chips, from: margin, to: width - margin, file: file, line: line)
        XCTAssertGreaterThan(lines.count, 1, "The groups are in one line", file: file, line: line)
        let gaps = zip(lines, lines.dropFirst()).map { String(format: "%.1f", $1[0].minY - $0[0].maxY) }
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

    /// Checks chips laid out in lines between `minX` and `maxX`: each in view and answering on 44 points,
    /// every line starting at `minX`, the chips of a line 6 apart and the touch areas of two lines meeting
    /// (their capsules, 32 points high in them, 12 apart). Returns the frames by line.
    @MainActor
    @discardableResult
    private func checkLines(of chips: [XCUIElement], from minX: CGFloat, to maxX: CGFloat, file: StaticString = #filePath, line: UInt = #line) -> [[CGRect]] {
        var lines: [[CGRect]] = []
        for chip in chips {
            let frame = chip.frame
            XCTAssertTrue(chip.isHittable, "\(chip.identifier) is not in view", file: file, line: line)
            XCTAssertEqual(frame.height, 44, accuracy: 0.5, "\(chip.identifier) does not answer on 44 points", file: file, line: line)
            XCTAssertGreaterThanOrEqual(frame.minX, minX - 0.5, "\(chip.identifier) starts before the margin", file: file, line: line)
            XCTAssertLessThanOrEqual(frame.maxX, maxX + 0.5, "\(chip.identifier) goes past the margin", file: file, line: line)
            if let last = lines.last?.last, abs(last.minY - frame.minY) < 1 {
                lines[lines.count - 1].append(frame)
            } else {
                lines.append([frame])
            }
        }
        for (index, chipsOfLine) in lines.enumerated() {
            XCTAssertEqual(chipsOfLine[0].minX, minX, accuracy: 0.5, "Line \(index + 1) does not start at the margin", file: file, line: line)
            for (previous, next) in zip(chipsOfLine, chipsOfLine.dropFirst()) {
                XCTAssertEqual(next.minX - previous.maxX, 6, accuracy: 0.5, "Chips of line \(index + 1) are not 6 apart", file: file, line: line)
            }
            if index > 0 {
                let gap = chipsOfLine[0].minY - lines[index - 1][0].maxY
                XCTAssertEqual(gap, 0, accuracy: 0.5, "The touch areas of lines \(index) and \(index + 1) overlap or are apart", file: file, line: line)
            }
        }
        return lines
    }

    /// Opens Pernas in the list with `prefix` and checks it: chosen and open, its muscles in a box 12 points
    /// below the first line, from margin to margin, the chips 9 points inside it in lines as those of the
    /// first line. A second tap on it goes back to Todos and closes the box.
    @MainActor
    private func checkRegionOpens(prefix: String, in app: XCUIApplication, screenshot: String, file: StaticString = #filePath, line: UInt = #line) {
        let region = app.buttons["\(prefix).filter.region.legs"]
        XCTAssertEqual(region.value as? String, "fechada", "Pernas is open at first", file: file, line: line)
        let muscles = legs.map { app.buttons["\(prefix).filter.\($0)"] }
        tapFilter(region, changing: muscles[0])
        XCTAssertTrue(muscles[0].waitForExistence(timeout: 10), "The muscles of Pernas are not shown", file: file, line: line)
        XCTAssertTrue(region.isSelected, "Pernas not chosen", file: file, line: line)
        XCTAssertEqual(region.value as? String, "aberta", "Pernas is not open", file: file, line: line)
        XCTAssertFalse(app.buttons["\(prefix).filter.all"].isSelected, "Todos still chosen", file: file, line: line)
        XCTAssertFalse(app.buttons["\(prefix).filter.chest"].exists, "A muscle of another region is shown", file: file, line: line)

        let box = element("\(prefix).muscles", in: app)
        XCTAssertTrue(box.waitForExistence(timeout: 10), "No box of the muscles", file: file, line: line)
        XCTAssertEqual(box.label, "Músculos de Pernas", file: file, line: line)
        let width = app.frame.width
        let frame = box.frame
        XCTAssertEqual(frame.minX, 16, accuracy: 0.5, "The box does not start at the margin", file: file, line: line)
        XCTAssertEqual(frame.maxX, width - 16, accuracy: 0.5, "The box does not end at the margin", file: file, line: line)
        // 12 between the capsules of the first line (6 inside their touch areas) and the box.
        let firstLine = ["all", "mine", "region.trunk", "region.back", "region.arms", "region.legs", "fullBody"]
            .map { app.buttons["\(prefix).filter.\($0)"].frame.maxY - 6 }
        XCTAssertEqual(frame.minY - (firstLine.max() ?? 0), 12, accuracy: 0.5, "The box is not 12 below the first line", file: file, line: line)
        let lines = checkLines(of: muscles, from: frame.minX + 9, to: frame.maxX - 9, file: file, line: line)
        if let top = lines.first?.first, let bottom = lines.last?.first {
            XCTAssertEqual(top.minY + 6 - frame.minY, 9, accuracy: 0.5, "The muscles are not 9 below the top of the box", file: file, line: line)
            XCTAssertEqual(frame.maxY - (bottom.maxY - 6), 9, accuracy: 0.5, "The muscles are not 9 above the bottom of the box", file: file, line: line)
        }
        recordMeasurement(
            "Medição: Pernas aberta em \(prefix), \(Int(width)) pt",
            "caixa \(String(format: "%.1f", frame.minX))–\(String(format: "%.1f", frame.maxX)) × "
                + "\(String(format: "%.1f", frame.minY))–\(String(format: "%.1f", frame.maxY)); \(lines.count) linhas de músculos"
        )
        attachScreenshot(named: screenshotName(screenshot, in: app), of: app)

        // A second tap on the region chosen: Todos again, the box closed.
        tapFilter(region, changing: muscles[0])
        XCTAssertTrue(muscles[0].waitForNonExistence(timeout: 10), "The muscles of Pernas are still shown", file: file, line: line)
        XCTAssertTrue(app.buttons["\(prefix).filter.all"].isSelected, "Todos not chosen again", file: file, line: line)
        XCTAssertEqual(region.value as? String, "fechada", "Pernas is still open", file: file, line: line)
    }

    @MainActor
    func testExercisesTabShowsEveryMuscle() throws {
        continueAfterFailure = false
        let app = launchOnTab("Exercícios", seed: seed)
        checkMusclesInView(prefix: "exercises", in: app)
        attachScreenshot(named: screenshotName("143-exercises-muscles", in: app), of: app)
        checkRegionOpens(prefix: "exercises", in: app, screenshot: "159-exercises-region-legs")

        // A muscle chosen: its region open, outlined and not chosen; the chips scroll with the list.
        let chest = chooseMuscle("chest", prefix: "exercises", in: app)
        XCTAssertTrue(waitForLabel(of: element("exercises.count", in: app), toBe: "9 exercícios"), "Chest not chosen")
        XCTAssertTrue(chest.isSelected, "Peito not chosen")
        let trunk = app.buttons["exercises.filter.region.trunk"]
        XCTAssertFalse(trunk.isSelected, "Tronco chosen with Peito")
        XCTAssertEqual(trunk.value as? String, "aberta", "Tronco is not open")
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
        let app = launchOnTab("Exercícios", seed: seed)
        let build = app.buttons["exercises.build"]
        XCTAssertTrue(build.waitForExistence(timeout: 10), "No Montar treino")
        build.tap()
        XCTAssertTrue(app.textFields["picker.search"].waitForExistence(timeout: 10), "The picker did not open")
        checkMusclesInView(prefix: "picker", in: app)
        attachScreenshot(named: screenshotName("145-picker-muscles", in: app), of: app)
        checkRegionOpens(prefix: "picker", in: app, screenshot: "160-picker-region-legs")

        let chest = chooseMuscle("chest", prefix: "picker", in: app)
        XCTAssertTrue(chest.isSelected, "Peito not chosen")
        XCTAssertEqual(app.buttons["picker.filter.region.trunk"].value as? String, "aberta", "Tronco is not open")
        // The first of the chest, in view on every screen width.
        XCTAssertTrue(pickerCard("Crucifixo", in: app).waitForExistence(timeout: 10), "The chest exercises are not shown")
        XCTAssertFalse(pickerCard("Rosca Direta", in: app).exists, "Exercises of other groups are shown")
        attachScreenshot(named: screenshotName("146-picker-muscles-chest", in: app), of: app)
    }
}
