import XCTest

/// Only in the branch prova-revisao: random touches with a fixed seed, on a store on disk. Every 25 touches the app
/// must be open, with something on screen and a way back to the tabs; at the end it is closed and opened again, and no
/// finished session may be missing or twice. What the robot itself finished, corrected and deleted comes from the app
/// (`ReviewProbe`), in a file of the Mac.
final class ReviewMonkeyUITests: IronFlowUITestCase {
    /// SplitMix64: the same seed gives the same touches.
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private struct Target {
        let key: String
        let label: String
        let frame: CGRect
        let isKey: Bool
    }

    private struct Finished {
        var sets: Int
        var startedAt: String
    }

    private let touches = 300
    private var history: [String] = []
    private var problems: [String] = []

    @MainActor
    func testNothingYet() throws {
        run("nada", dice: 20_261_231, seed: [])
    }

    @MainActor
    func testEverydayUse() throws {
        run("uso", dice: 20_261_232, seed: [
            "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)",
            "workout:Pull:Barra Fixa (Pegada Aberta)|Remada Curvada (Barra)|Rosca Direta (Barra)",
            "workout:Pernas:Agachamento Livre (Barra)",
            "set-types:Push", "group:Push:1-2", "plan:Pull:1|4", "plan:Push:3|5", "exercise-note:Supino Reto (Barra):Banco no furo 4",
            "own-exercise:Puxada na Máquina Articulada:back:machine:lever:lats:biceps|upperBack", "prototype-history-list",
            "weights:81.2@14|80.6@7|80.1@1", "profile:180:2300",
        ])
    }

    @MainActor
    func testThreeYears() throws {
        run("3anos", dice: 20_261_233, seed: [
            "workout:Push:Supino Reto (Barra)|Supino Inclinado (Halter)|Desenvolvimento (Halter)|Tríceps Corda (Polia)",
            "plan:Push:1|3|5", "training-years:3", "profile:180:2300",
        ])
    }

    // MARK: - The run

    @MainActor
    private func run(_ name: String, dice number: UInt64, seed: [String]) {
        continueAfterFailure = true
        var dice = Dice(state: number)
        let folder = "/tmp/ironflow-revisao"
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let log = "\(folder)/\(name).log"
        try? FileManager.default.removeItem(atPath: log)
        var opening = 0
        func arguments() -> [String] {
            opening += 1
            let minutes = min(opening * 20, 11 * 60)
            return ["-ui-testing", "-ui-store", "robo-\(name)", "-ui-review-log", log,
                    "-ui-now", String(format: "2026-10-16T%02d:%02d", 12 + minutes / 60, minutes % 60)]
        }

        let app = XCUIApplication()
        var first = arguments() + ["-ui-store-new"]
        if !seed.isEmpty {
            let list = seed.joined(separator: ",")
            first += ["-ui-seed", list.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? list]
        }
        app.launchArguments = first
        app.launch()
        XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 240), "O Início não apareceu")

        func open() {
            app.launchArguments = arguments()
            app.launch()
            XCTAssertTrue(element("home.header", in: app).waitForExistence(timeout: 120), "O Início não apareceu ao abrir de novo")
        }
        func problem(_ text: String, at count: Int) {
            let last = history.suffix(10).joined(separator: "\n    ")
            let line = "ROBO|PROBLEMA|\(name)|semente \(number)|toque \(count)|\(text)\n    últimos toques:\n    \(last)"
            problems.append(line)
            print(line)
            XCTFail("\(text) (semente \(number), toque \(count))")
            attachScreenshot(named: "robo-\(name)-problema-\(problems.count)", of: app)
        }

        let start = Date()
        var done = 0
        var outside = 0
        while done < touches, Date().timeIntervalSince(start) < 45 * 60 {
            if app.state != .runningForeground {
                if app.state == .notRunning || app.state == .unknown {
                    problem("O app fechou sozinho", at: done)
                    open()
                } else {
                    // A touch that opened the iPhone's Settings, or the Home Screen: not the app's fault.
                    outside += 1
                    history.append("(voltou ao app)")
                    app.activate()
                    _ = app.wait(for: .runningForeground, timeout: 20)
                }
                continue
            }
            guard let screen = try? app.snapshot() else {
                if app.state == .runningForeground { problem("A tela não respondeu à leitura", at: done); open() }
                continue
            }
            act(on: app, screen: screen, dice: &dice)
            done += 1
            if done % 25 == 0 {
                guard app.state == .runningForeground else { continue }
                // A screen caught in the middle of its animation has no text for a moment: empty only when it stays so.
                if !waitUntilTrue({ ((try? app.snapshot()).map { texts(of: $0) } ?? 0) >= 3 }, timeout: 8) { problem("A tela ficou vazia", at: done) }
                if !returnToTheTabs(app) {
                    problem("Não achei o caminho de volta às abas", at: done)
                    app.terminate()
                    open()
                }
                let tab = ["Início", "Treinos", "Exercícios", "Histórico", "Ajustes"][(done / 25) % 5]
                let button = app.tabBars.buttons[tab]
                if !button.waitForExistence(timeout: 5) { _ = returnToTheTabs(app) }
                guard button.waitForExistence(timeout: 10) else {
                    problem("As abas não voltaram", at: done)
                    app.terminate()
                    open()
                    continue
                }
                button.tap()
                if !waitUntilTrue({ button.isSelected }, timeout: 15) {
                    button.tap()
                    if !waitUntilTrue({ button.isSelected }, timeout: 15) { problem("A aba \(tab) não abriu", at: done) }
                }
                if let shown = try? app.snapshot(), texts(of: shown) < 5 { problem("A aba \(tab) está vazia", at: done) }
                if done % 50 == 0 { finishTheWorkout(app) }
                print("ROBO|conferido|\(name)|\(done) toques|\(Int(Date().timeIntervalSince(start))) s")
            }
        }
        print("ROBO|toques|\(name)|\(done)|fora do app \(outside)|\(Int(Date().timeIntervalSince(start))) s")
        if done < touches { XCTFail("Só \(done) toques em 45 minutos") }
        attachScreenshot(named: "robo-\(name)-fim", of: app)

        app.terminate()
        open()
        check(log, name: name, problem: { problem($0, at: done) })
        openTab("Histórico", in: app)
        attachScreenshot(named: "robo-\(name)-historico-depois", of: app)
        recordMeasurement("Medição: robô \(name)", (["\(done) toques, semente \(number)"] + problems).joined(separator: "\n"))
    }

    /// Every 50 touches, what the random touches rarely reach: the workout in progress with a set done is finished, or,
    /// without one, a workout is started for the next ones. Nothing here fails the test: the store is checked at the end.
    @MainActor
    private func finishTheWorkout(_ app: XCUIApplication) {
        let bar = app.buttons["session.bar"], name = element("session.name", in: app)
        guard bar.exists else {
            app.tabBars.buttons["Treinos"].tap()
            let start = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Iniciar ")).firstMatch
            guard start.waitForExistence(timeout: 5), start.isHittable else { return }
            start.tap()
            if name.waitForExistence(timeout: 10) { note("iniciou um treino", nil, 0, 0) }
            _ = returnToTheTabs(app)
            return
        }
        bar.tap()
        guard name.waitForExistence(timeout: 10) else { return }
        let done = app.buttons.matching(NSPredicate(format: "identifier == %@ AND selected == true", "session.set.check"))
        let undone = app.buttons.matching(NSPredicate(format: "identifier == %@ AND selected == false", "session.set.check"))
        if !done.firstMatch.exists, undone.firstMatch.exists, undone.firstMatch.isHittable { undone.firstMatch.tap() }
        let finish = app.buttons["session.finish"], save = app.buttons["finish.save"]
        if finish.exists, finish.isHittable { finish.tap() }
        if save.waitForExistence(timeout: 6), save.isEnabled, save.isHittable {
            save.tap()
            if name.waitForNonExistence(timeout: 12) { note("concluiu o treino", nil, 0, 0) }
        }
        _ = returnToTheTabs(app)
    }

    /// What the store had at the first opening, plus what was finished, less what was deleted, is what it has now.
    @MainActor
    private func check(_ log: String, name: String, problem: (String) -> Void) {
        guard let text = try? String(contentsOfFile: log, encoding: .utf8) else {
            XCTFail("Sem o registro do app em \(log)")
            return
        }
        let lines = text.split(separator: "\n").map(String.init)
        guard let first = lines.firstIndex(of: "FIM"), let last = lines.lastIndex(of: "INICIO"), first < last else {
            XCTFail("Registro do app incompleto: \(lines.count) linhas")
            return
        }
        func finished(_ part: ArraySlice<String>) -> [String: Finished] {
            var found: [String: Finished] = [:]
            for line in part where line.hasPrefix("FEITA|") {
                let parts = line.split(separator: "|").map(String.init)
                if found[parts[1]] != nil { problem("O treino \(parts[1]) está duas vezes no banco") }
                found[parts[1]] = Finished(sets: Int(parts[3]) ?? 0, startedAt: parts[2])
            }
            return found
        }
        let before = finished(lines[...first])
        let after = finished(lines[last...])
        func ids(_ prefix: String) -> [String] { lines.filter { $0.hasPrefix(prefix + "|") }.map { String($0.dropFirst(prefix.count + 1)) } }
        let concluded = ids("CONCLUIU"), deleted = Set(ids("APAGOU")), corrected = Set(ids("CORRIGIU"))
        let expected = Set(before.keys).union(concluded).subtracting(deleted)
        let missing = expected.subtracting(after.keys), extra = Set(after.keys).subtracting(expected)
        if Set(concluded).count != concluded.count { problem("Um treino foi concluído duas vezes") }
        if !missing.isEmpty { problem("Sumiram \(missing.count) treinos concluídos: \(missing.prefix(5))") }
        if !extra.isEmpty { problem("Apareceram \(extra.count) treinos que ninguém concluiu: \(extra.prefix(5))") }
        for (id, session) in before where !corrected.contains(id) && !deleted.contains(id) {
            if let now = after[id], now.sets != session.sets { problem("O treino \(id) tinha \(session.sets) séries e agora tem \(now.sets)") }
        }
        let starts = Dictionary(grouping: after.values, by: \.startedAt).filter { $0.value.count > 1 }.count
        let startsBefore = Dictionary(grouping: before.values, by: \.startedAt).filter { $0.value.count > 1 }.count
        if starts > startsBefore { problem("\(starts) treinos com o mesmo começo") }
        let loose = lines[last...].first { $0.hasPrefix("SOLTAS|") } ?? "?"
        print("ROBO|banco|\(name)|antes \(before.count)|concluídos \(concluded.count)|corrigidos \(corrected.count)|apagados \(deleted.count)|depois \(after.count)|\(loose)|aberturas \(lines.filter { $0 == "INICIO" }.count)")
    }

    // MARK: - Touches

    /// One touch: most on a button or a field chosen at random, some anywhere, some a scroll, a swipe, a hold or twice.
    @MainActor
    private func act(on app: XCUIApplication, screen: any XCUIElementSnapshot, dice: inout Dice) {
        let area = screen.frame
        func touch(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        }
        let all = targets(of: screen)
        let keys = all.filter(\.isKey), others = all.filter { !$0.isKey }
        let roll = Int.random(in: 0..<100, using: &dice)
        if roll < 12 || others.isEmpty {
            let x = CGFloat.random(in: 40...(area.width - 40), using: &dice), y = CGFloat.random(in: 160...(area.height - 160), using: &dice)
            let ways: [(String, CGFloat, CGFloat)] = [("cima", 0, -260), ("cima", 0, -260), ("baixo", 0, 260), ("esquerda", -230, 0), ("direita", 230, 0)]
            let way = ways[Int.random(in: 0..<ways.count, using: &dice)]
            let end = CGPoint(x: min(max(x + way.1, 8), area.width - 8), y: min(max(y + way.2, 70), area.height - 60))
            note("arrastar para \(way.0)", nil, x, y)
            touch(x, y).press(forDuration: 0.05, thenDragTo: touch(end.x, end.y))
            return
        }
        if roll < 18 {
            let x = CGFloat.random(in: 10...(area.width - 10), using: &dice), y = CGFloat.random(in: 65...(area.height - 40), using: &dice)
            note("tocar em qualquer lugar", nil, x, y)
            touch(x, y).tap()
            return
        }
        // With the keyboard open, half of the touches are digits.
        let pool = !keys.isEmpty && Bool.random(using: &dice) ? keys : others
        // Each kind of button has the same chance, however many there are of it.
        let kinds = Dictionary(grouping: pool, by: \.key)
        let kind = kinds.keys.sorted()[Int.random(in: 0..<kinds.count, using: &dice)]
        let same = kinds[kind] ?? []
        let target = same[Int.random(in: 0..<same.count, using: &dice)]
        let x = target.frame.midX, y = target.frame.midY
        if roll < 24 {
            note("tocar duas vezes", target, x, y)
            touch(x, y).doubleTap()
        } else if roll < 28 {
            note("segurar", target, x, y)
            touch(x, y).press(forDuration: 0.8)
        } else {
            note("tocar", target, x, y)
            touch(x, y).tap()
        }
    }

    private func note(_ gesture: String, _ target: Target?, _ x: CGFloat, _ y: CGFloat) {
        let line = "\(history.count + 1). \(gesture) \(target.map { "[\($0.key)] “\($0.label.prefix(50))”" } ?? "") em (\(Int(x)), \(Int(y)))"
        history.append(line)
        print("ROBO|\(line)")
    }

    /// The buttons, fields and keys within reach of a finger.
    @MainActor
    private func targets(of screen: any XCUIElementSnapshot) -> [Target] {
        let area = screen.frame.insetBy(dx: 4, dy: 0)
        var found: [Target] = []
        func walk(_ node: any XCUIElementSnapshot) {
            let kinds: [XCUIElement.ElementType] = [.button, .textField, .textView, .switch, .menuItem, .key, .slider, .datePicker, .pickerWheel, .link]
            let middle = CGPoint(x: node.frame.midX, y: node.frame.midY)
            if kinds.contains(node.elementType), node.isEnabled, node.frame.width > 4, node.frame.height > 4,
               area.contains(middle), middle.y > 62, middle.y < area.maxY - 20 {
                let isKey = node.elementType == .key
                let name = node.identifier.isEmpty ? node.label : node.identifier
                found.append(Target(key: isKey ? "tecla \(node.label)" : name, label: node.label, frame: node.frame, isKey: isKey))
            }
            for child in node.children { walk(child) }
        }
        walk(screen)
        return found
    }

    /// How many texts are on screen.
    @MainActor
    private func texts(of screen: any XCUIElementSnapshot) -> Int {
        var count = 0
        func walk(_ node: any XCUIElementSnapshot) {
            if !node.label.isEmpty, node.elementType != .application, node.elementType != .window, screen.frame.intersects(node.frame) { count += 1 }
            for child in node.children { walk(child) }
        }
        walk(screen)
        return count
    }

    /// Goes back to the tabs as a person does: closes the keyboard, the menu, the question, the sheet or the screen.
    @MainActor
    private func returnToTheTabs(_ app: XCUIApplication) -> Bool {
        let home = app.tabBars.buttons["Início"]
        let exits: Set<String> = [
            "addToWorkout.cancel", "bmr.close", "choice.close", "customize.done", "exercise.back", "finish.continue", "history.calendar.close",
            "history.correct.cancel", "history.correct.type.cancel", "history.customize.done", "history.day.close", "history.filter.cancel",
            "machineTypes.done", "metric.editor.cancel", "move.cancel", "muscles.done", "note.cancel", "options.cancel", "ownRest.cancel", "plan.back",
            "plan.sheet.cancel", "planUpdate.skip", "rest.cancel", "session.minimize", "workout.back", "workout.name.cancel", "workout.ordering.done",
            "workoutPicker.cancel", "picker.cancel", "exerciseForm.cancel", "BackButton",
        ]
        let words: Set<String> = ["Cancelar", "Fechar", "Voltar", "Voltar ao treino", "Continuar editando", "Descartar", "Pronto", "OK", "Agora não", "Histórico", "Treinos"]
        for attempt in 1...20 {
            if home.exists, home.isHittable { return true }
            guard app.state == .runningForeground, let screen = try? app.snapshot() else { return false }
            let all = targets(of: screen).filter { !$0.isKey }
            // The last ones in the tree are over the others: a sheet over a sheet.
            let ways = all.filter { exits.contains($0.key) } + all.filter { !exits.contains($0.key) && words.contains($0.label) && $0.frame.minY < screen.frame.maxY - 90 }
            let point: CGPoint
            if let way = ways.reversed().first(where: { words.contains($0.label) && attempt % 3 == 0 }) ?? ways.last(where: { exits.contains($0.key) }) ?? ways.last, attempt % 4 != 0 {
                point = CGPoint(x: way.frame.midX, y: way.frame.midY)
                note("voltar às abas por", way, point.x, point.y)
            } else {
                // Outside a menu.
                point = CGPoint(x: 14, y: 80)
                note("voltar às abas tocando fora", nil, point.x, point.y)
            }
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
            if attempt == 10 {
                // A sheet with no button of its own: pulled down.
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            }
        }
        return home.exists && home.isHittable
    }
}
