import XCTest
@testable import Quench

final class StatsAndSchedulerTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func date(_ d: Int, _ h: Int, _ m: Int) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 10, day: d, hour: h, minute: m))!
    }
    private func tmpURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("quench-\(UUID().uuidString)/stats.json")
    }
    private func suite() -> UserDefaults {
        let name = "quench.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    // MARK: Stats

    func testCountersAndPersistence() {
        let url = tmpURL()
        let now = Date()
        let s = StatsStore(fileURL: url, calendar: cal)
        s.recordShown(at: now); s.recordShown(at: now); s.recordDone(at: now); s.recordSnoozed(at: now)
        XCTAssertEqual(s.stats(for: now), DayStats(shown: 2, done: 1, snoozed: 1))
        let reloaded = StatsStore(fileURL: url, calendar: cal)
        XCTAssertEqual(reloaded.stats(for: now), DayStats(shown: 2, done: 1, snoozed: 1))
        reloaded.resetAll()
        XCTAssertEqual(StatsStore(fileURL: url, calendar: cal).stats(for: now), DayStats())
    }

    func testStreakSkipsUnscheduledDaysAndStopsAtMiss() {
        var settings = Settings(); settings.dailyGoal = 3
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        // Wed 14 (today, in progress), Tue 13 ✓, Mon 12 ✓, Sun 11 + Sat 10 unscheduled, Fri 9 ✓, Thu 8 ✗
        let today = date(14, 12, 0)
        for d in [13, 12, 9] { for _ in 0..<3 { s.recordDone(at: date(d, 12, 0)) } }
        XCTAssertEqual(s.streak(settings: settings, now: today), 3)
        for _ in 0..<3 { s.recordDone(at: today) }
        XCTAssertEqual(s.streak(settings: settings, now: today), 4)
    }

    func testRecentReturnsOldestFirst() {
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        let r = s.recent(count: 7, now: date(14, 12, 0))
        XCTAssertEqual(r.count, 7)
        XCTAssertTrue(r.first!.date < r.last!.date)
    }

    // MARK: Scheduler (pure computation; no timers started)

    private func scheduler(now: Date) -> Scheduler {
        Scheduler(store: SettingsStore(defaults: suite()), defaults: suite(), calendar: cal, now: { now })
    }
    private func hm(_ d: Date) -> String {
        let c = cal.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    func testPlainNext() {
        let s = scheduler(now: date(14, 10, 3))
        let n = s.computeNext(from: date(14, 10, 3))!
        XCTAssertEqual(hm(n.date), "10:10")
        XCTAssertEqual(n.kind, .regular)
    }

    func testSnoozeOverridesNextAndIsDroppedByPause() {
        let now = date(14, 10, 3)
        let s = scheduler(now: now)
        s.snooze()
        XCTAssertEqual(s.computeNext(from: now)?.kind, .snoozed)
        XCTAssertEqual(hm(s.computeNext(from: now)!.date), "10:08")
        s.pause(for: 3600)
        XCTAssertNil(s.snoozeUntil)
        XCTAssertEqual(s.computeNext(from: now)?.kind, .regular)
    }

    func testPauseDelaysToFirstSlotAfterPause() {
        let now = date(14, 10, 5)
        let s = scheduler(now: now)
        s.pause(for: 3600)                                  // until 11:05
        XCTAssertTrue(s.isPaused)
        XCTAssertEqual(hm(s.computeNext(from: now)!.date), "11:10")
        s.resume()
        XCTAssertFalse(s.isPaused)
        XCTAssertEqual(hm(s.computeNext(from: now)!.date), "10:10")
    }

    func testPauseUntilTomorrowStartsNextMorning() {
        let now = date(14, 15, 0)
        let s = scheduler(now: now)
        s.pauseUntilTomorrow()
        let n = s.computeNext(from: now)!.date
        XCTAssertEqual(cal.component(.day, from: n), 15)
        XCTAssertEqual(hm(n), "10:00")
    }

    func testSkipNextJumpsOneSlot() {
        let now = date(14, 10, 3)
        let s = scheduler(now: now)
        s.skipNext()
        XCTAssertEqual(hm(s.computeNext(from: now)!.date), "10:20")
    }

    func testEveningRollsToNextWorkday() {
        let now = date(16, 17, 5)   // Friday after the last slot
        let s = scheduler(now: now)
        let n = s.computeNext(from: now)!.date
        XCTAssertEqual(cal.component(.weekday, from: n), 2)
        XCTAssertEqual(hm(n), "10:00")
    }

    func testDisabledMeansNoNext() {
        let store = SettingsStore(defaults: suite())
        store.update { $0.enabled = false }
        let now = date(14, 10, 3)
        let s = Scheduler(store: store, defaults: suite(), calendar: cal, now: { now })
        XCTAssertNil(s.computeNext(from: now))
    }

    func testPauseStateSurvivesRelaunch() {
        let d = suite()
        let now = date(14, 10, 5)
        let store = SettingsStore(defaults: suite())
        let a = Scheduler(store: store, defaults: d, calendar: cal, now: { now })
        a.pause(for: 3600)
        let b = Scheduler(store: store, defaults: d, calendar: cal, now: { now })
        XCTAssertTrue(b.isPaused)
    }
}
