import XCTest

/// The icon of the app on the iPhone's Home Screen: the one it comes with ("Escuro") in the modes the iPhone offers
/// (default, dark, clear and tinted) and each of the three alternatives, chosen with the hook of the Debug builds
/// (`-ui-app-icon`). It takes the screenshots the owner looks at; that the four are in the app is checked by
/// `AppConfigurationTests` and in the Release build. Only in the run started by hand: it depends on the iPhone's own
/// screens.
final class AppIconUITests: IronFlowUITestCase {
    @MainActor
    private var homeScreen: XCUIApplication {
        XCUIApplication(bundleIdentifier: "com.apple.springboard")
    }

    /// Goes to the page of the Home Screen with the app.
    @MainActor
    private func showTheIcon() {
        // Pressed while the notice of the change still leaves, the button does nothing.
        let app = XCUIApplication()
        XCUIDevice.shared.press(.home)
        if !waitUntilTrue({ app.state != .runningForeground }, timeout: 10) {
            XCUIDevice.shared.press(.home)
        }
        let icon = homeScreen.icons["Fiolift"].firstMatch
        XCTAssertTrue(icon.waitForExistence(timeout: 20), "Fiolift is not on the Home Screen")
        for _ in 0..<4 where !icon.isHittable {
            homeScreen.swipeLeft()
        }
        XCTAssertTrue(waitUntilSettled(icon, timeout: 20), "Fiolift is not in sight")
    }

    /// The whole screen, and the icon alone at full size.
    @MainActor
    private func attachHomeScreen(_ name: String) {
        let screen = XCUIScreen.main.screenshot()
        let whole = XCTAttachment(screenshot: screen)
        whole.name = "193-icone-\(name)"
        whole.lifetime = .keepAlways
        add(whole)
        let icon = homeScreen.icons["Fiolift"].firstMatch.frame.insetBy(dx: -12, dy: -12)
        if let image = piece(icon, of: screen.image) {
            let close = XCTAttachment(image: image, quality: .original)
            close.name = "193-icone-\(name)-de-perto"
            close.lifetime = .keepAlways
            add(close)
        }
    }

    @MainActor
    private func piece(_ area: CGRect, of image: UIImage) -> UIImage? {
        let pixels = CGRect(x: area.minX * image.scale, y: area.minY * image.scale, width: area.width * image.scale, height: area.height * image.scale)
        return image.cgImage?.cropping(to: pixels.integral).map { UIImage(cgImage: $0) }
    }

    /// Chooses `icon` in the app and closes the iPhone's notice that it changed.
    @MainActor
    private func choose(_ icon: String) {
        let app = launchApp(extraArguments: ["-ui-app-icon", icon])
        let notice = homeScreen.alerts.firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 20) || app.alerts.firstMatch.exists, "The iPhone did not say the icon changed to \(icon)")
        let ok = notice.exists ? notice.buttons.firstMatch : app.alerts.firstMatch.buttons.firstMatch
        ok.tap()
        XCTAssertTrue(waitUntilTrue({ !notice.exists && !app.alerts.firstMatch.exists }, timeout: 20), "The notice of \(icon) is still there")
    }

    @MainActor
    func testTheAlternativeIcons() throws {
        for icon in ["Sombra", "Claro", "Noite", "AppIcon"] {
            choose(icon)
            showTheIcon()
            attachHomeScreen(icon == "AppIcon" ? "escuro-de-volta" : icon.lowercased())
        }
    }

    @MainActor
    func testTheIconInTheModesOfTheHomeScreen() throws {
        launchApp().terminate()
        showTheIcon()
        attachHomeScreen("escuro-padrao")
        let screen = homeScreen
        // An empty part of the page, held: the icons shake, and "Edit" offers the look of the icons.
        screen.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 2)
        let edit = screen.buttons.matching(NSPredicate(format: "label IN %@", ["Edit", "Editar"])).firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10), "No Edit:\n\(screen.debugDescription)")
        edit.tap()
        let customize = screen.buttons.matching(NSPredicate(format: "label IN %@", ["Customize", "Personalizar"])).firstMatch
        XCTAssertTrue(customize.waitForExistence(timeout: 10), "No Customize:\n\(screen.debugDescription)")
        customize.tap()
        for (name, labels) in [("escuro-modo-escuro", ["Dark", "Escuro"]), ("escuro-transparente", ["Clear", "Transparente"]), ("escuro-tingido", ["Tinted", "Tingido", "Com Tom"]), ("escuro-modo-padrao", ["Default", "Padrão"])] {
            let mode = screen.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", labels)).firstMatch
            guard mode.waitForExistence(timeout: 10) else {
                XCTFail("No \(labels[0]):\n\(screen.debugDescription)")
                continue
            }
            let before = icons()
            mode.tap()
            // The icons fade to the new look, some time after the tap: first they change, then they stop.
            XCTAssertTrue(waitUntilTrue({ self.icons() != before }, timeout: 20), "\(labels[0]) did not change the icons")
            XCTAssertTrue(waitUntilTheIconsAreStill(), "\(labels[0]): the icons are still changing")
            attachHomeScreen(name)
        }
    }

    /// The rows of icons down to the one of the app, without the clock above them and the panel below.
    @MainActor
    private func icons() -> Data? {
        let screen = XCUIScreen.main.screenshot().image
        let top = homeScreen.icons["Reminders"].firstMatch
        let bottom = homeScreen.icons["Fiolift"].firstMatch.frame.maxY
        let start = top.exists ? top.frame.minY : bottom - 80
        return piece(CGRect(x: 0, y: start, width: screen.size.width, height: bottom - start), of: screen)?.pngData()
    }

    /// Four equal readings in a row, half a second apart.
    @MainActor
    private func waitUntilTheIconsAreStill() -> Bool {
        var last = icons()
        var equal = 0
        return waitUntilTrue({
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            let now = self.icons()
            equal = now == last ? equal + 1 : 0
            last = now
            return equal >= 3
        }, timeout: 30)
    }
}
