import XCTest
@testable import Quench

final class SettingsTests: XCTestCase {
    private func suite() -> UserDefaults {
        let name = "quench.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testDefaultsMatchOriginalBehaviour() {
        let s = Settings()
        XCTAssertEqual(s.weekdays, [2, 3, 4, 5, 6])
        XCTAssertEqual(s.windows.map { [$0.start, $0.end] }, [[600, 780], [840, 1020]])
        XCTAssertEqual(s.intervalMinutes, 10)
        XCTAssertEqual(s.snoozeMinutes, 5)
        XCTAssertEqual(s.popupSeconds, 25)
        XCTAssertEqual(s.corner, .topRight)
    }

    func testValidationClampsRanges() {
        var s = Settings()
        s.intervalMinutes = 0; s.snoozeMinutes = 999; s.popupSeconds = 1; s.dailyGoal = 0
        s.weekdays = [0, 1, 9]
        let v = s.validated()
        XCTAssertEqual(v.intervalMinutes, 1)
        XCTAssertEqual(v.snoozeMinutes, 60)
        XCTAssertEqual(v.popupSeconds, 10)
        XCTAssertEqual(v.dailyGoal, 1)
        XCTAssertEqual(v.weekdays, [1])
    }

    func testOverlappingWindowsMergeAndInvalidOnesDrop() {
        var s = Settings()
        s.windows = [TimeWindow(start: 840, end: 1020), TimeWindow(start: 600, end: 700),
                     TimeWindow(start: 650, end: 780), TimeWindow(start: 900, end: 800)]
        let v = s.validated()
        XCTAssertEqual(v.windows.map { [$0.start, $0.end] }, [[600, 780], [840, 1020]])
    }

    func testWindowCountIsCapped() {
        var s = Settings()
        s.windows = (0..<8).map { TimeWindow(start: $0 * 100, end: $0 * 100 + 50) }
        XCTAssertEqual(s.validated().windows.count, Settings.maxWindows)
    }

    func testDecodingEmptyJSONGivesDefaultsAndPartialKeepsValues() throws {
        let empty = try JSONDecoder().decode(Settings.self, from: Data("{}".utf8))
        XCTAssertEqual(empty, Settings(windows: empty.windows))
        let partial = try JSONDecoder().decode(Settings.self, from: Data(#"{"snoozeMinutes":15,"enabled":false}"#.utf8))
        XCTAssertEqual(partial.snoozeMinutes, 15)
        XCTAssertFalse(partial.enabled)
        XCTAssertEqual(partial.intervalMinutes, 10)
    }

    func testStorePersistsAndReloads() {
        let d = suite()
        let store = SettingsStore(defaults: d)
        store.update { $0.intervalMinutes = 20; $0.snoozeMinutes = 10 }
        let reloaded = SettingsStore(defaults: d)
        XCTAssertEqual(reloaded.settings.intervalMinutes, 20)
        XCTAssertEqual(reloaded.settings.snoozeMinutes, 10)
    }

    func testStoreValidatesOnUpdateAndResetKeepsOnboarding() {
        let store = SettingsStore(defaults: suite())
        store.update { $0.intervalMinutes = 5000; $0.hasOnboarded = true }
        XCTAssertEqual(store.settings.intervalMinutes, 180)
        store.reset()
        XCTAssertEqual(store.settings.intervalMinutes, 10)
        XCTAssertTrue(store.settings.hasOnboarded)
    }

    func testCorruptStoredDataFallsBackToDefaults() {
        let d = suite()
        d.set(Data("not json".utf8), forKey: SettingsStore.key)
        XCTAssertEqual(SettingsStore(defaults: d).settings.intervalMinutes, 10)
    }

    func testVersionComparison() {
        XCTAssertTrue(UpdateChecker.isNewer("1.10.0", than: "1.9.2"))
        XCTAssertTrue(UpdateChecker.isNewer("2.0", than: "1.99.99"))
        XCTAssertFalse(UpdateChecker.isNewer("1.0.0", than: "1.0.0"))
        XCTAssertFalse(UpdateChecker.isNewer("0.9.9", than: "1.0.0"))
        XCTAssertFalse(UpdateChecker.isNewer("1.0.0-beta", than: "1.0.0"))
    }
}

private extension Settings {
    init(windows: [TimeWindow]) { self.init(); self.windows = windows }
}
