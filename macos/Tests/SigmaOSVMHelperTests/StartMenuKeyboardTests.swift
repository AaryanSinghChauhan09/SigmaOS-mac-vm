import Testing
@testable import SigmaOSVMHelper

@Suite("Start menu keyboard routing")
struct StartMenuKeyboardTests {
    @Test("Keyboard detail names which keys stay with macOS")
    func detail() {
        #expect(StartMenuPresentation.keyboardRouting(.defaults)
            == "Brightness, Mission Control, Spotlight, Dictation, Do Not Disturb, Media stay with macOS.")
        #expect(StartMenuPresentation.keyboardRouting(KeyboardRoutingPreferences(
            brightness: .sigmaos, missionControl: .sigmaos, spotlight: .sigmaos,
            dictation: .sigmaos, doNotDisturb: .sigmaos, media: .sigmaos
        )) == "Brightness, Mission Control, Spotlight, Dictation, Do Not Disturb, Media go to SigmaOS.")
        #expect(StartMenuPresentation.keyboardRouting(KeyboardRoutingPreferences(
            brightness: .macOS, missionControl: .sigmaos, spotlight: .sigmaos,
            dictation: .sigmaos, doNotDisturb: .sigmaos, media: .sigmaos
        )) == "Brightness stays with macOS · Mission Control, Spotlight, Dictation, Do Not Disturb, Media go to SigmaOS.")
    }

    @Test("Keyboard detail counts kept shortcuts with macOS")
    func shortcutCount() {
        var preferences = KeyboardRoutingPreferences.defaults
        preferences.shortcuts = [KeptShortcut(keyCode: 123, modifiers: .control, key: "←")]
        #expect(StartMenuPresentation.keyboardRouting(preferences)
            == "Brightness, Mission Control, Spotlight, Dictation, Do Not Disturb, Media, 1 shortcut stay with macOS.")
        preferences = KeyboardRoutingPreferences(
            brightness: .sigmaos, missionControl: .sigmaos, spotlight: .sigmaos,
            dictation: .sigmaos, doNotDisturb: .sigmaos, media: .sigmaos,
            shortcuts: [
                KeptShortcut(keyCode: 123, modifiers: .control, key: "←"),
                KeptShortcut(keyCode: 124, modifiers: .control, key: "→"),
            ]
        )
        #expect(StartMenuPresentation.keyboardRouting(preferences)
            == "2 shortcuts stay with macOS · Brightness, Mission Control, Spotlight, Dictation, Do Not Disturb, Media go to SigmaOS.")
    }
}
