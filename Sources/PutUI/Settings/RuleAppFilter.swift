import Foundation
import PutCore

/// Narrows the Rules tab to one app's rules, as opened from the menu bar's
/// "Edit Rules for <app>" item. Only the active layout's rules are listed, to
/// match the rest of the tab; `countElsewhere` tells the user about the rest.
public struct RuleAppFilter: Equatable, Sendable {
    public let bundleID: String
    public let appName: String

    public init(bundleID: String, appName: String) {
        self.bundleID = bundleID
        self.appName = appName
    }

    func visible(_ rules: [Rule]) -> [Rule] {
        rules.filter { $0.matchCriteria.bundleID == bundleID }
    }

    /// Rules for this app in every layout except the active one.
    func countElsewhere(layouts: [PutCore.Layout], activeLayoutID: UUID) -> Int {
        layouts
            .filter { $0.id != activeLayoutID }
            .reduce(0) { total, layout in total + visible(layout.rules).count }
    }

    /// Keeps `current` when it's still listed, otherwise the first listed rule,
    /// so opening the filter lands on something to edit.
    func selection(current: Rule.ID?, among visible: [Rule]) -> Rule.ID? {
        if let current, visible.contains(where: { $0.id == current }) { return current }
        return visible.first?.id
    }
}
