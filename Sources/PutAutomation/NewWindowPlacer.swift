import AppKit
import Foundation
import OSLog
import PutCore
import PutWindows

/// Places new windows of the apps in `AutoTriggerSettings.newWindowBundleIDs`
/// as they open. App launch covers apps that start with their windows; this
/// covers apps that stay running and open more, Finder being the usual one.
@MainActor
public final class NewWindowPlacer {
    /// Finder sets a new window's frame after the created notification fires,
    /// so reading it straight away sees a placeholder.
    static let settleDelay: Duration = .milliseconds(300)
    /// Retries while another restore holds the coordinator or Mission Control
    /// is open.
    static let busyRetryDelays: [Duration] = [.milliseconds(500), .seconds(1), .seconds(2)]

    private let state: AppState
    private let coordinator: ActionCoordinator
    private let observer: WindowCreationObserver
    private let log: Logger = PutLog.logger(category: "automation.newWindows")
    private var workspaceObservers: [NSObjectProtocol] = []
    private var settingsTask: Task<Void, Never>?

    public init(
        state: AppState,
        coordinator: ActionCoordinator,
        observer: WindowCreationObserver = WindowCreationObserver())
    {
        self.state = state
        self.coordinator = coordinator
        self.observer = observer
    }

    public func start() {
        observer.onWindowCreated = { [weak self] window in self?.windowCreated(window) }
        let centre = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            workspaceObservers.append(centre.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.sync() }
            })
        }
        observeSettings()
        sync()
    }

    public func stop() {
        for token in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        workspaceObservers.removeAll()
        settingsTask?.cancel()
        settingsTask = nil
        observer.stop()
    }

    /// Re-attach after a change that could alter which apps are watched. Also
    /// picks up Accessibility trust granted after launch on the next app launch.
    public func sync() {
        observer.sync(bundleIDs: Set(state.config.autoTriggers.newWindowBundleIDs))
    }

    static func shouldPlace(bundleID: String, settings: AutoTriggerSettings, layout: PutCore.Layout?) -> Bool {
        guard settings.newWindowBundleIDs.contains(bundleID), let layout else { return false }
        return layout.rules.contains { $0.matchCriteria.bundleID == bundleID && $0.isEnabled && $0.autoPlace }
    }

    private func observeSettings() {
        settingsTask?.cancel()
        settingsTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let changed = AsyncStream<Void> { continuation in
                    withObservationTracking {
                        _ = self.state.config.autoTriggers.newWindowBundleIDs
                    } onChange: {
                        continuation.yield()
                        continuation.finish()
                    }
                }
                for await _ in changed {
                    break
                }
                if Task.isCancelled { return }
                sync()
            }
        }
    }

    private func windowCreated(_ window: CreatedWindow) {
        guard Self.shouldPlace(
            bundleID: window.bundleID,
            settings: state.config.autoTriggers,
            layout: state.activeLayout)
        else { return }
        Task { [weak self] in await self?.place(window) }
    }

    private func place(_ window: CreatedWindow) async {
        try? await Task.sleep(for: Self.settleDelay)
        guard let handle = await Task.detached(priority: .userInitiated, operation: { window.handle() }).value else {
            return
        }
        for delay in [Duration.zero] + Self.busyRetryDelays {
            if delay > .zero { try? await Task.sleep(for: delay) }
            switch await coordinator.restore(windowsForUI: [handle], source: .auto) {
            case .droppedBusy:
                continue
            case .applied, .noMatch, .untrusted:
                return
            }
        }
        log.info("New \(window.bundleID, privacy: .public) window not placed: restores stayed busy")
    }
}
