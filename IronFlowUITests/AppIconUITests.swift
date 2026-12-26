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
        XCUIDevice.shared.press(.home)
        let icon = homeScreen.icons["Fiolift"].firstMatch
        XCTAssertTrue(icon.waitForExistence(timeout: 20), "Fiolift is not on the Home Screen")
        for _ in 0..<4 where !icon.isHittable {
            homeScreen.swipeLeft()
        }
        XCTAssertTrue(waitUntilSettled(icon, timeout: 20), "Fiolift is not in sight")
    }

    @MainActor
    private func attachHomeScreen(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "193-icone-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Chooses `icon` in the app and closes the iPhone's notice that it changed.
    @MainActor
    private func choose(_ icon: String) {
        let app = launchApp(extraArguments: ["-ui-app-icon", icon])
        let notice = homeScreen.alerts.firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 20) || app.alerts.firstMatch.exists, "The iPhone did not say the icon changed to \(icon)")
        let ok = notice.exists ? notice.buttons.firstMatch : app.alerts.firstMatch.buttons.firstMatch
        ok.tap()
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
            mode.tap()
            // The icons are drawn again; two equal screenshots in a row say they are done.
            _ = waitUntilTheScreenIsStill()
            attachHomeScreen(name)
        }
    }

    @MainActor
    private func waitUntilTheScreenIsStill() -> Bool {
        var last = XCUIScreen.main.screenshot().pngRepresentation
        return waitUntilTrue({
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            let now = XCUIScreen.main.screenshot().pngRepresentation
            defer { last = now }
            return now == last
        }, timeout: 15)
    }
}
