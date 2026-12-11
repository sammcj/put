import Foundation
import PutCore
import Testing

@Suite("AutoTriggerSettings new-window apps")
struct NewWindowSettingsTests {
    @Test
    func configWithoutTheKeyPlacesNewFinderWindows() throws {
        let json = Data(#"{"onDisplayChange":true,"onAppLaunch":true,"onWake":true}"#.utf8)
        let settings = try JSONDecoder().decode(AutoTriggerSettings.self, from: json)
        #expect(settings.newWindowBundleIDs == ["com.apple.finder"])
    }

    @Test
    func emptyListStaysOff() throws {
        let json = Data(#"{"newWindowBundleIDs":[]}"#.utf8)
        let settings = try JSONDecoder().decode(AutoTriggerSettings.self, from: json)
        #expect(settings.newWindowBundleIDs.isEmpty)
    }

    @Test
    func listRoundTrips() throws {
        var settings = AutoTriggerSettings()
        settings.newWindowBundleIDs = ["com.apple.finder", "com.apple.Safari"]
        let decoded = try JSONDecoder().decode(AutoTriggerSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.newWindowBundleIDs == ["com.apple.finder", "com.apple.Safari"])
    }
}
