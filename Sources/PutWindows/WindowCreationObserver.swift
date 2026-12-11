import AppKit
import ApplicationServices
import Foundation
import OSLog
import PutCore

/// A window `WindowCreationObserver` saw open. `AXUIElement` is safe to hand
/// across threads for a single read pass; see `WindowHandle`.
public struct CreatedWindow: @unchecked Sendable {
    let element: AXUIElement
    public let pid: pid_t
    public let bundleID: String

    /// A handle for the window, or nil when it isn't a standard window (a
    /// sheet, panel, popover or Finder's desktop). Reads AX attributes
    /// synchronously, so call it off the main actor.
    public func handle() -> WindowHandle? {
        WindowProbe.handle(forCreatedWindow: element, pid: pid, bundleID: bundleID)
    }
}

/// Reports new windows in chosen apps through the AX window-created
/// notification. macOS calls in only when a window opens, so watching an idle
/// app costs nothing, and only apps passed to `sync(bundleIDs:)` are watched.
@MainActor
public final class WindowCreationObserver {
    public struct App: Equatable, Sendable {
        public let pid: pid_t
        public let bundleID: String
    }

    public var onWindowCreated: (CreatedWindow) -> Void = { _ in }

    /// Registering is a synchronous round trip to the app, so a hung app could
    /// otherwise hold the main thread for the default AX timeout of 6 s.
    private static let messagingTimeout: Float = 1

    private let log = PutLog.logger(category: "windows.creation")
    private var observers: [pid_t: (observer: AXObserver, app: App)] = [:]
    /// Retained while anything is attached, so a callback never reaches a freed
    /// observer.
    private var retainedSelf: Unmanaged<WindowCreationObserver>?

    public init() {}

    /// Watch the running apps whose bundle ID is in `bundleIDs` and stop
    /// watching the rest. Cheap to call when nothing changed. An app that
    /// refused registration (Accessibility not granted yet, or still starting)
    /// is retried on the next call.
    public func sync(bundleIDs: Set<String>) {
        let running = NSWorkspace.shared.runningApplications.compactMap { app -> App? in
            guard !app.isTerminated,
                  let bundleID = app.bundleIdentifier,
                  WindowProbe.isTargetable(pid: app.processIdentifier, policy: app.activationPolicy, bundleID: bundleID)
            else { return nil }
            return App(pid: app.processIdentifier, bundleID: bundleID)
        }
        let wanted = Self.wanted(running: running, bundleIDs: bundleIDs)
        let wantedPIDs = Set(wanted.map(\.pid))
        for pid in observers.keys where !wantedPIDs.contains(pid) {
            detach(pid)
        }
        guard AXIsProcessTrusted() else { return }
        for app in wanted where observers[app.pid] == nil {
            attach(app)
        }
    }

    public func stop() {
        for pid in Array(observers.keys) {
            detach(pid)
        }
    }

    static func wanted(running: [App], bundleIDs: Set<String>) -> [App] {
        running.filter { bundleIDs.contains($0.bundleID) }
    }

    fileprivate func windowCreated(_ element: AXUIElement, pid: pid_t) {
        guard let app = observers[pid]?.app else { return }
        onWindowCreated(CreatedWindow(element: element, pid: pid, bundleID: app.bundleID))
    }

    private func attach(_ app: App) {
        var created: AXObserver?
        guard AXObserverCreate(app.pid, windowCreatedCallback, &created) == .success, let created else {
            log.debug("AXObserverCreate failed for \(app.bundleID, privacy: .public)")
            return
        }
        let appElement = AXUIElementCreateApplication(app.pid)
        AXUIElementSetMessagingTimeout(appElement, Self.messagingTimeout)
        let retained = retainedSelf ?? Unmanaged.passRetained(self)
        let result = AXObserverAddNotification(
            created,
            appElement,
            kAXWindowCreatedNotification as CFString,
            retained.toOpaque())
        guard result == .success else {
            if retainedSelf == nil { retained.release() }
            log.debug("\(app.bundleID, privacy: .public) refused window-created notifications (\(result.rawValue))")
            return
        }
        retainedSelf = retained
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observers[app.pid] = (created, app)
        log.info("Watching \(app.bundleID, privacy: .public) for new windows")
    }

    private func detach(_ pid: pid_t) {
        guard let entry = observers.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(entry.observer), .commonModes)
        if observers.isEmpty {
            retainedSelf?.release()
            retainedSelf = nil
        }
    }
}

/// AX delivers on the run loop the source was added to, which is the main one.
private func windowCreatedCallback(
    _: AXObserver,
    _ element: AXUIElement,
    _: CFString,
    _ refcon: UnsafeMutableRawPointer?)
{
    guard let refcon else { return }
    var pid: pid_t = 0
    guard AXUIElementGetPid(element, &pid) == .success else { return }
    let observer = Unmanaged<WindowCreationObserver>.fromOpaque(refcon).takeUnretainedValue()
    let window = CreatedWindowElement(element: element)
    MainActor.assumeIsolated {
        observer.windowCreated(window.element, pid: pid)
    }
}

/// Carries the element into the main-actor closure; see `CreatedWindow`.
private struct CreatedWindowElement: @unchecked Sendable {
    let element: AXUIElement
}
