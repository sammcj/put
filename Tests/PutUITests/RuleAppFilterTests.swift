import Foundation
import PutCore
@testable import PutUI
import Testing

@Suite("RuleAppFilter")
struct RuleAppFilterTests {
    private let finder = RuleAppFilter(bundleID: "com.apple.finder", appName: "Finder")

    @Test
    func keepsOnlyTheAppsRules() {
        let mine = makeRule(bundleID: "com.apple.finder")
        let other = makeRule(bundleID: "com.apple.Safari")
        #expect(finder.visible([other, mine]).map(\.id) == [mine.id])
    }

    @Test
    func countsRulesInOtherLayoutsOnly() {
        let active = PutCore.Layout(name: "Desk", rules: [makeRule(bundleID: "com.apple.finder")])
        let travel = PutCore.Layout(name: "Travel", rules: [
            makeRule(bundleID: "com.apple.finder"),
            makeRule(bundleID: "com.apple.finder"),
            makeRule(bundleID: "com.apple.Safari")
        ])
        #expect(finder.countElsewhere(layouts: [active, travel], activeLayoutID: active.id) == 2)
    }

    @Test
    func selectsFirstVisibleRuleWhenSelectionIsFilteredOut() {
        let first = makeRule(bundleID: "com.apple.finder")
        let second = makeRule(bundleID: "com.apple.finder")
        #expect(finder.selection(current: UUID(), among: [first, second]) == first.id)
        #expect(finder.selection(current: nil, among: [first, second]) == first.id)
    }

    @Test
    func keepsSelectionThatIsStillVisible() {
        let first = makeRule(bundleID: "com.apple.finder")
        let second = makeRule(bundleID: "com.apple.finder")
        #expect(finder.selection(current: second.id, among: [first, second]) == second.id)
    }

    @Test
    func selectsNothingWhenAppHasNoRules() {
        #expect(finder.selection(current: UUID(), among: []) == nil)
    }
}
