import XCTest

/// The BMR calculator ("Calcular TMB"), opened from the calorie goal's editor: each choice saved at
/// once, the result following it, "Fechar" back to the editor and the suggested goal used as the goal.
/// Runs on an in-memory store and empty preferences.
final class BMRCalculatorUITests: IronFlowUITestCase {
    @MainActor
    func testChoicesUpToUsingTheGoal() throws {
        continueAfterFailure = false
        let app = launchOnHome(seed: ["weights:80@1", "profile:180:2300"], extraArguments: longToastArguments)
        openCalculator(in: app)

        let intro = element("bmr.intro", in: app)
        XCTAssertEqual(intro.label, "A taxa metabólica basal é o quanto o seu corpo gasta parado. Usamos o seu peso (80 kg) e a sua altura (180 cm).")
        let message = element("bmr.message", in: app)
        XCTAssertEqual(message.label, "Escolha o sexo e a data de nascimento para ver o resultado.")
        XCTAssertFalse(app.buttons["bmr.use"].exists, "A goal to use without a result")
        XCTAssertTrue(app.buttons["bmr.activity.moderate"].isSelected, "Moderado is not the default")
        XCTAssertTrue(app.buttons["bmr.goal.maintain"].isSelected, "Manter is not the default")

        let male = app.buttons["bmr.sex.male"]
        male.tap()
        // One tap only: twice, on a cold and very slow machine, the message did not change after it (runs
        // 48466234094 and 51262392866). The failure says if the choice was made, so a lost tap and a message
        // that stayed behind are told apart.
        XCTAssertTrue(
            waitForLabel(of: message, toBe: "Falta escolher a data de nascimento completa."),
            "Message: \(message.label); Masculino selected: \(male.isSelected)"
        )
        XCTAssertTrue(male.isSelected)

        // 1 de janeiro of the most recent year of the menu: 15 years old today.
        let year = Calendar(identifier: .gregorian).component(.year, from: .now) - 15
        choose("1", in: "bmr.birth.day", app: app)
        choose("janeiro", in: "bmr.birth.month", app: app)
        choose("\(year)", in: "bmr.birth.year", app: app)

        // 10 × 80 + 6,25 × 180 − 5 × 15 + 5 = 1.855; spent 1.855 × 1,55 = 2.875,25, kept as the goal.
        let goal = element("bmr.result.goal", in: app)
        XCTAssertTrue(waitForLabel(of: goal, toBe: "meta sugerida: 2.880 kcal"), "Goal: \(goal.label)")
        XCTAssertEqual(element("bmr.result.bmr", in: app).label, "TMB: 1.860 kcal")
        XCTAssertEqual(element("bmr.result.expenditure", in: app).label, "gasto do dia: 2.880 kcal")
        XCTAssertEqual(element("bmr.note", in: app).label, "Valores em kcal por dia · meta para manter o peso")
        XCTAssertFalse(message.exists, "Message shown with the result")

        // Lightly active and losing weight: 1.855 × 1,375 = 2.550,63, minus 400.
        app.buttons["bmr.activity.light"].tap()
        app.buttons["bmr.goal.lose"].tap()
        XCTAssertTrue(waitForLabel(of: goal, toBe: "meta sugerida: 2.150 kcal"), "Goal: \(goal.label)")
        XCTAssertEqual(element("bmr.result.expenditure", in: app).label, "gasto do dia: 2.550 kcal")
        XCTAssertEqual(element("bmr.note", in: app).label, "Valores em kcal por dia · meta para perder peso (\u{2212}400 kcal por dia)")
        XCTAssertTrue(app.buttons["bmr.activity.light"].isSelected)
        XCTAssertFalse(app.buttons["bmr.activity.moderate"].isSelected)

        // "Fechar" goes back to the editor, and the choices were saved.
        app.buttons["bmr.close"].tap()
        XCTAssertTrue(intro.waitForNonExistence(timeout: 10), "Calculator not closed")
        let field = app.textFields["metric.editor.field"]
        XCTAssertTrue(field.exists, "The editor closed with the calculator")
        app.buttons["metric.editor.bmr"].tap()
        XCTAssertTrue(waitForLabel(of: goal, toBe: "meta sugerida: 2.150 kcal"), "Choices lost: \(goal.label)")

        // Using the goal closes both sheets and says so on the Início.
        let use = app.buttons["bmr.use"]
        XCTAssertEqual(use.label, "Usar 2.150 kcal como meta")
        use.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 10), "Editor not closed")
        // The notice comes while both sheets close, and the test may only look again seconds later: it
        // stays 15 s here (longToastArguments) and its text is checked as soon as it shows.
        let toast = app.staticTexts["toast"]
        XCTAssertTrue(waitForLabel(of: toast, toBe: "Meta de 2.150 kcal salva", timeout: 5), "No notice after using the goal")
        let card = app.buttons["home.metric.dailyCalorieGoal"]
        XCTAssertTrue(card.label.contains("2.150 kcal"), "Goal: \(card.label)")
    }

    /// The choices saved before open the calculator with its result: screenshots 87 and 88.
    @MainActor
    func testCalculatorWithSavedChoices() throws {
        continueAfterFailure = false
        let app = launchOnHome(seed: ["weights:80@1", "profile:180:2300", "bmr:male:30:lose"])
        openCalculator(in: app)

        XCTAssertTrue(app.buttons["bmr.sex.male"].isSelected)
        XCTAssertEqual(app.buttons["bmr.birth.day"].value as? String, "1")
        XCTAssertEqual(app.buttons["bmr.birth.month"].value as? String, "janeiro")
        XCTAssertTrue(app.buttons["bmr.activity.moderate"].isSelected)
        XCTAssertTrue(app.buttons["bmr.goal.lose"].isSelected)
        attachScreenshot(named: "87-bmr-calculator", of: app)

        // 10 × 80 + 6,25 × 180 − 5 × 30 + 5 = 1.780; spent 1.780 × 1,55 = 2.759; goal 2.759 − 400.
        XCTAssertEqual(element("bmr.result.bmr", in: app).label, "TMB: 1.780 kcal")
        XCTAssertEqual(element("bmr.result.expenditure", in: app).label, "gasto do dia: 2.760 kcal")
        XCTAssertEqual(element("bmr.result.goal", in: app).label, "meta sugerida: 2.360 kcal")
        let close = app.buttons["bmr.close"]
        let closeBefore = close.frame
        for _ in 0..<4 where !close.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(close.isHittable, "The end of the calculator was not reached")
        // Scrolled to its end, the calculator has no empty space below "Fechar".
        let window = app.windows.firstMatch.frame
        recordMeasurement(
            "Medição fim da calculadora",
            "Fechar em \(Int(closeBefore.minY))–\(Int(closeBefore.maxY)) antes de rolar e \(Int(close.frame.minY))–\(Int(close.frame.maxY)) depois, tela de \(Int(window.height)) pt"
        )
        XCTAssertGreaterThan(close.frame.maxY, window.maxY - 100, "Empty space below Fechar: \(close.frame) in \(window)")
        XCTAssertEqual(app.buttons["bmr.use"].label, "Usar 2.360 kcal como meta")
        attachScreenshot(named: "88-bmr-result", of: app)
    }

    // MARK: - Support

    /// Opens the calorie goal's editor and, from it, the calculator. This test is the first of its CI
    /// machine, when a tap can be lost as on the tabs (runs 45679941197, 45688000220 and 45754157149: 6 to
    /// 21 s from the launch to the automation, "Calculator not shown" and the menus of the date of birth),
    /// so when the editor or the calculator has not opened in 5 s and what opens it can still be tapped, it
    /// is tapped once more. Nothing waits when the first tap works.
    @MainActor
    private func openCalculator(in app: XCUIApplication) {
        let card = app.buttons["home.metric.dailyCalorieGoal"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "No calorie goal on the Início")
        let link = app.buttons["metric.editor.bmr"]
        card.tap()
        if !link.waitForExistence(timeout: 5), card.exists, card.isHittable {
            card.tap()
        }
        XCTAssertTrue(link.waitForExistence(timeout: 10), "No link to the calculator")
        XCTAssertEqual(link.label, "Calcular pela minha TMB")
        let intro = element("bmr.intro", in: app)
        link.tap()
        if !intro.waitForExistence(timeout: 5), link.exists, link.isHittable {
            link.tap()
        }
        XCTAssertTrue(intro.waitForExistence(timeout: 10), "Calculator not shown")
    }

    /// Opens a menu of the date of birth, picks `option` and waits until its box shows it. A lost tap (see
    /// `openCalculator`) leaves the menu closed or the option not taken, so the choice is made once more
    /// from what is on the screen: a menu still open is used as it is, a closed one is opened again.
    @MainActor
    private func choose(_ option: String, in menu: String, app: XCUIApplication) {
        let box = app.buttons[menu]
        let items = app.buttons.matching(NSPredicate(format: "label == %@", option))
        for attempt in 0..<2 {
            if attempt == 0 || !items.firstMatch.exists {
                box.tap()
            }
            guard items.firstMatch.waitForExistence(timeout: 10) else { continue }
            let item = items.allElementsBoundByIndex.first { $0.isHittable } ?? items.firstMatch
            item.tap()
            // Up to 10 s, as the other waits for a value: with the menu closing over the sheet's glass, the
            // box has taken more than 5 s to show the choice on a slow machine (seen in CI).
            if box.waitForValue(option, timeout: 10) {
                return
            }
        }
        XCTFail("\(menu) shows \(String(describing: box.value)) instead of '\(option)'")
    }
}
