@testable import PutWindows
import Testing

@MainActor
@Suite("WindowCreationObserver")
struct WindowCreationObserverTests {
    @Test
    func watchesOnlyListedApps() {
        let finder = WindowCreationObserver.App(pid: 10, bundleID: "com.apple.finder")
        let safari = WindowCreationObserver.App(pid: 11, bundleID: "com.apple.Safari")
        #expect(WindowCreationObserver.wanted(running: [finder, safari], bundleIDs: ["com.apple.finder"]) == [finder])
        #expect(WindowCreationObserver.wanted(running: [finder, safari], bundleIDs: []).isEmpty)
    }

    @Test
    func onlyStandardWindowsArePlaced() {
        #expect(WindowProbe.isNewWindowCandidate(subrole: "AXStandardWindow"))
        for subrole in ["AXDialog", "AXFloatingWindow", "AXSystemDialog", "AXDesktop"] {
            #expect(!WindowProbe.isNewWindowCandidate(subrole: subrole))
        }
        #expect(!WindowProbe.isNewWindowCandidate(subrole: nil))
    }
}
