import Foundation
import Testing

/// Checks the app's build configuration as it ends up in the compiled bundle.
///
/// The project file is maintained without Xcode's UI, so these values are
/// verified here instead of being assumed.
struct AppConfigurationTests {
    @Test("Bundle identifier is br.com.fiolift.app")
    func bundleIdentifier() {
        #expect(Bundle.main.bundleIdentifier == "br.com.fiolift.app")
    }

    @Test("Development language is Brazilian Portuguese")
    func developmentLanguage() {
        #expect(Bundle.main.developmentLocalization == "pt-BR")
    }

    @Test("Display name is Fiolift")
    func displayName() {
        let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        #expect(displayName == "Fiolift")
    }

    /// "Escuro" (`AppIcon`) and the three to choose from: what the iPhone reads to show and to change them. The CI
    /// looks for the drawings of the four in the Release build.
    @Test("The app comes with its icon and the three alternatives")
    func appIcons() throws {
        let icons = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
        #expect(primary["CFBundleIconName"] as? String == "AppIcon")
        let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: [String: Any]])
        #expect(Set(alternates.keys) == ["Sombra", "Claro", "Noite"])
        for (name, icon) in alternates {
            #expect(icon["CFBundleIconName"] as? String == name)
        }
    }

    /// The app is dark only. This key makes the system draw everything dark, whatever the device
    /// setting: the screens, the launch screen, alerts, menus, sheets and the keyboard. It is read here
    /// from the Debug build; the CI reads it again from the Release build.
    @Test("The app is dark only: UIUserInterfaceStyle is Dark")
    func appIsDarkOnly() {
        let style = Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String
        #expect(style == "Dark")
    }
}
