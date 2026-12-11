import AppKit
import PutAutomation
import SwiftUI

/// The apps whose new windows are placed as they open. Only apps with rules in
/// the active layout can be added, since nothing would place the others.
struct NewWindowAppsRow: View {
    @Bindable var state: AppState
    let persister: ConfigPersister

    var body: some View {
        LabeledContent("On new window") {
            HStack(spacing: 6) {
                ForEach(state.config.autoTriggers.newWindowBundleIDs, id: \.self) { bundleID in
                    chip(for: bundleID)
                }
                Menu("Add App") {
                    ForEach(addableBundleIDs, id: \.self) { bundleID in
                        Button(Self.appName(for: bundleID)) { add(bundleID) }
                    }
                }
                .fixedSize()
                .disabled(addableBundleIDs.isEmpty)
            }
        }
    }

    private func chip(for bundleID: String) -> some View {
        HStack(spacing: 3) {
            Text(Self.appName(for: bundleID))
            Button {
                state.config.autoTriggers.newWindowBundleIDs.removeAll { $0 == bundleID }
                persister.scheduleWrite()
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .help("Stop placing new \(Self.appName(for: bundleID)) windows")
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(.quaternary, in: Capsule())
    }

    private var addableBundleIDs: [String] {
        let listed = Set(state.config.autoTriggers.newWindowBundleIDs)
        let withRules = Set(state.activeLayout?.rules.map(\.matchCriteria.bundleID) ?? [])
        return withRules.subtracting(listed).sorted {
            Self.appName(for: $0).localizedCaseInsensitiveCompare(Self.appName(for: $1)) == .orderedAscending
        }
    }

    private func add(_ bundleID: String) {
        state.config.autoTriggers.newWindowBundleIDs.append(bundleID)
        persister.scheduleWrite()
    }

    static func appName(for bundleID: String) -> String {
        if let name = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName {
            return name
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }
}
