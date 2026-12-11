import Foundation
@testable import PutAutomation
import PutCore
import PutTestSupport
import Testing

@MainActor
@Suite("NewWindowPlacer")
struct NewWindowPlacerTests {
    private func layout(_ rules: [Rule]) -> PutCore.Layout {
        PutCore.Layout(name: "Desk", rules: rules)
    }

    private func finderRule(autoPlace: Bool = true, isEnabled: Bool = true) -> Rule {
        var rule = Rule(
            matchCriteria: MatchCriteria(bundleID: "com.apple.finder", applyToAllWindows: true),
            targetDisplay: makeDisplayFingerprint(),
            frame: WindowFrame(absolute: .zero, normalised: .full),
            restoreComponents: .sizeOnly)
        rule.autoPlace = autoPlace
        rule.isEnabled = isEnabled
        return rule
    }

    @Test
    func placesListedAppWithAnAutomaticRule() {
        #expect(NewWindowPlacer.shouldPlace(
            bundleID: "com.apple.finder",
            settings: AutoTriggerSettings(),
            layout: layout([finderRule()])))
    }

    @Test
    func skipsAppsNotInTheList() {
        var settings = AutoTriggerSettings()
        settings.newWindowBundleIDs = []
        #expect(!NewWindowPlacer.shouldPlace(
            bundleID: "com.apple.finder",
            settings: settings,
            layout: layout([finderRule()])))
    }

    @Test
    func skipsRulesOptedOutOfAutomaticPlacement() {
        let settings = AutoTriggerSettings()
        #expect(!NewWindowPlacer.shouldPlace(
            bundleID: "com.apple.finder", settings: settings, layout: layout([finderRule(autoPlace: false)])))
        #expect(!NewWindowPlacer.shouldPlace(
            bundleID: "com.apple.finder", settings: settings, layout: layout([finderRule(isEnabled: false)])))
        #expect(!NewWindowPlacer.shouldPlace(bundleID: "com.apple.finder", settings: settings, layout: nil))
    }
}
