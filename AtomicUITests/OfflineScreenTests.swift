import XCTest
#if os(iOS)
import UIKit
#endif

/// Offline Mode, switched on in Settings, on an iPhone, an iPad and a Mac. The app starts anew for every step, so that what
/// it shows is what it has kept. The pictures come from the web, so this needs a connection.
@MainActor
final class OfflineScreenTests: ScreenTestCase {
    #if os(iOS)
    private var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone" }
    #else
    private let device = "mac"
    #endif

    private func keep(_ name: String) { keepScreenshot("\(device)-offline-\(name)") }

    /// Signed out, in a build that can sign in.
    private func start() {
        app.terminate()
        launch(settings: ["debug_account": ""])
        XCTAssertTrue(button(startingWith: "Hydrogen").waitForExistence(timeout: 20))
    }

    private func openElement(_ name: String) {
        start()
        tap(button(startingWith: name))
        expect("Atomic Weight")
        // The picture is from the web.
        Thread.sleep(forTimeInterval: 5)
    }

    private func openLearn() {
        start()
        #if os(iOS)
        tap(app.buttons["Learn"].firstMatch)
        #else
        tap(app.descendants(matching: .any).matching(identifier: "learn").firstMatch)
        #endif
        expect("Your guides")
        Thread.sleep(forTimeInterval: 4)
    }

    private func openAccount() {
        start()
        tap(app.buttons["Account"].firstMatch)
        expect("Usage Statistics")
    }

    /// The only switch in Settings.
    private var offlineSwitch: XCUIElement {
        app.switches.firstMatch.exists ? app.switches.firstMatch : app.checkBoxes.firstMatch
    }

    private func openSettings() {
        start()
        #if os(iOS)
        tap(app.buttons["Settings"].firstMatch)
        #else
        app.typeKey(",", modifierFlags: .command)
        #endif
        expect("Offline Mode")
        scroll(to: offlineSwitch)
    }

    private func isSwitchedOn() -> Bool { String(describing: offlineSwitch.value ?? "") == "1" }

    private func setOffline(_ isOn: Bool) {
        openSettings()
        if isSwitchedOn() != isOn {
            // On an iPhone the row is a switch too, which only answers where the switch itself is.
            let inner = offlineSwitch.switches.firstMatch
            press(inner.exists ? inner : offlineSwitch)
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertEqual(isSwitchedOn(), isOn, "Offline Mode did not change")
        keep(isOn ? "settings-on" : "settings-off")
    }

    func testOfflineMode() {
        setOffline(false)
        openElement("Lithium")
        keep("1-online-lithium")
        openLearn()
        keep("1-online-learn")
        openAccount()
        expect("Sign in with Google")

        setOffline(true)
        openSettings()
        XCTAssertTrue(isSwitchedOn(), "Offline Mode was forgotten")

        openElement("Lithium")
        keep("2-seen-lithium")
        let spectrum = button(startingWith: "Emission Spectrum")
        #if os(iOS)
        // A Mac goes to what is clicked by itself.
        scroll(to: spectrum)
        keep("2-spectrum")
        #endif
        press(spectrum)
        keep("2-spectrum-panel")
        openElement("Sodium")
        keep("2-unseen-sodium")

        // The guides that were fetched before, and not the text that stands in for them.
        openLearn()
        XCTAssertFalse(element(containing: "Turn it off in Settings").exists)
        keep("2-learn")

        openAccount()
        expect("Offline Mode is on")
        XCTAssertFalse(element(containing: "Sign in with Google").exists)
        keep("2-account")

        setOffline(false)
        openElement("Sodium")
        keep("3-online-sodium")
    }
}
