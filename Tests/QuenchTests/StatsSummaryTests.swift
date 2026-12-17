import XCTest
@testable import Quench

final class StatsSummaryTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.firstWeekday = 2
        return c
    }()

    private func date(_ month: Int, _ d: Int, _ h: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: month, day: d, hour: h))!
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
    private func sips(_ s: StatsStore, _ n: Int, on day: Date) { for _ in 0..<n { s.recordDone(at: day) } }

    // MARK: Store

    func testDecodesV1FilesWithoutDismissed() throws {
        let url = tmpURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let s0 = StatsStore(fileURL: url, calendar: cal)
        let key = s0.key(for: Date())
        try Data(#"{"\#(key)":{"shown":4,"done":3,"snoozed":1}}"#.utf8).write(to: url)
        XCTAssertEqual(StatsStore(fileURL: url, calendar: cal).stats(for: Date()), DayStats(shown: 4, done: 3, snoozed: 1, dismissed: 0))
    }

    func testDismissedPersistsAndRemoveDoneStopsAtZero() {
        let url = tmpURL()
        let now = Date()
        let s = StatsStore(fileURL: url, calendar: cal)
        s.recordDismissed(at: now)
        s.recordDone(at: now)
        XCTAssertTrue(s.removeDone(at: now))
        XCTAssertFalse(s.removeDone(at: now))
        XCTAssertEqual(StatsStore(fileURL: url, calendar: cal).stats(for: now), DayStats(dismissed: 1))
    }

    func testKeepsAYearOfHistory() {
        let url = tmpURL()
        let s = StatsStore(fileURL: url, calendar: cal)
        let old = cal.date(byAdding: .day, value: -400, to: Date())!
        s.recordDone(at: old)
        XCTAssertEqual(StatsStore(fileURL: url, calendar: cal).stats(for: old).done, 1)
    }

    // MARK: Summary

    /// Goal 3, Mon–Fri. Today is Wed Oct 14 (2 sips so far). Tracking began Thu Oct 1.
    private func weekFixture() -> (StatsStore, Settings) {
        var settings = Settings(); settings.dailyGoal = 3
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        sips(s, 1, on: date(10, 1))     // previous period: Thu 1 (1), Fri 2, Mon 5, Tue 6, Wed 7 (0) → avg 0.2
        s.recordShown(at: date(10, 2))
        sips(s, 3, on: date(10, 8))     // Thu ✓
        s.recordShown(at: date(10, 9))  // Fri ✗ (scheduled, no sips)
        sips(s, 4, on: date(10, 11))    // Sun: not scheduled, but sipped → counted ✓
        sips(s, 3, on: date(10, 12))    // Mon ✓
        sips(s, 5, on: date(10, 13))    // Tue ✓ (best day)
        sips(s, 2, on: date(10, 14))    // Wed, today, in progress
        s.recordSnoozed(at: date(10, 13)); s.recordDismissed(at: date(10, 12))
        return (s, settings)
    }

    func testWeekSummary() {
        let (s, settings) = weekFixture()
        let sum = StatsSummary(range: .week, store: s, settings: settings, now: date(10, 14), calendar: cal)
        XCTAssertEqual(sum.start, cal.startOfDay(for: date(10, 8)))
        XCTAssertEqual(sum.totalSips, 17)
        XCTAssertEqual(sum.countedDays, 5)           // 8, 9, 11, 12, 13 — not Sat 10, not today
        XCTAssertEqual(sum.averagePerDay, 3.0, accuracy: 0.001)
        XCTAssertEqual(sum.goalMetDays, 4)
        XCTAssertEqual(sum.goalRate, 0.8, accuracy: 0.001)
        XCTAssertEqual(sum.bestDay?.sips, 5)
        XCTAssertEqual(sum.bestDay?.date, cal.startOfDay(for: date(10, 13)))
        XCTAssertEqual(sum.longestStreak, 2)
        XCTAssertEqual(sum.snoozed, 1)
        XCTAssertEqual(sum.dismissed, 1)
        XCTAssertEqual(sum.previousAverage ?? -1, 0.2, accuracy: 0.001)
        XCTAssertEqual(sum.buckets.count, 7)
        XCTAssertEqual(sum.buckets.map(\.sips), [3, 0, 0, 4, 3, 5, 2])
    }

    func testTodayCountsOnceGoalIsMet() {
        let (s, settings) = weekFixture()
        s.recordDone(at: date(10, 14))
        let sum = StatsSummary(range: .week, store: s, settings: settings, now: date(10, 14), calendar: cal)
        XCTAssertEqual(sum.countedDays, 6)
        XCTAssertEqual(sum.goalMetDays, 5)
        XCTAssertEqual(sum.longestStreak, 3)
    }

    func testDaysBeforeTrackingStartedAreNotCounted() {
        var settings = Settings(); settings.dailyGoal = 3
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        sips(s, 3, on: date(10, 13))
        let sum = StatsSummary(range: .month, store: s, settings: settings, now: date(10, 14), calendar: cal)
        XCTAssertEqual(sum.countedDays, 1)
        XCTAssertEqual(sum.goalRate, 1.0, accuracy: 0.001)
        XCTAssertNil(sum.previousAverage)
        XCTAssertNil(sum.averageChange)
    }

    func testEmptyStoreHasNoCountedDays() {
        let sum = StatsSummary(range: .year, store: StatsStore(fileURL: tmpURL(), calendar: cal),
                               settings: Settings(), now: date(10, 14), calendar: cal)
        XCTAssertEqual(sum.countedDays, 0)
        XCTAssertEqual(sum.averagePerDay, 0)
        XCTAssertNil(sum.bestDay)
    }

    func testBucketCountsPerRange() {
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        let now = date(10, 14)
        func buckets(_ r: StatsRange) -> [StatsBucket] {
            StatsSummary(range: r, store: s, settings: Settings(), now: now, calendar: cal).buckets
        }
        XCTAssertEqual(buckets(.week).count, 7)
        XCTAssertEqual(buckets(.month).count, 30)
        XCTAssertEqual(buckets(.sixMonths).count, 26)
        XCTAssertEqual(buckets(.sixMonths).last?.start, cal.startOfDay(for: date(10, 12)))   // Monday of this week
        let year = buckets(.year)
        XCTAssertEqual(year.count, 12)
        XCTAssertEqual(year.first?.start, cal.date(from: DateComponents(year: 2025, month: 11, day: 1)))
        XCTAssertEqual(year.last?.start, cal.date(from: DateComponents(year: 2026, month: 10, day: 1)))
    }

    func testBucketAverageUsesCountedDays() {
        var settings = Settings(); settings.dailyGoal = 3
        let s = StatsStore(fileURL: tmpURL(), calendar: cal)
        sips(s, 4, on: date(9, 1))   // Tue: first tracked day
        sips(s, 2, on: date(9, 2))
        let sum = StatsSummary(range: .year, store: s, settings: settings, now: date(10, 14), calendar: cal)
        let sep = sum.buckets.first { $0.start == cal.date(from: DateComponents(year: 2026, month: 9, day: 1)) }!
        XCTAssertEqual(sep.sips, 6)
        XCTAssertEqual(sep.countedDays, 22)          // the 22 weekdays of September 2026
        XCTAssertEqual(sep.average, 6.0 / 22, accuracy: 0.001)
        XCTAssertEqual(sum.buckets.first?.countedDays, 0)   // before tracking began
    }

    // MARK: Undo

    private func app() -> AppState {
        AppState(store: SettingsStore(defaults: suite()), stats: StatsStore(fileURL: tmpURL()),
                 messages: MessageStore(defaults: suite()), updates: UpdateChecker(defaults: suite()))
    }

    func testUndoTakesBackSipsInOrder() {
        let a = app()
        XCTAssertNil(a.lastUndoableSip())
        let t1 = Date().addingTimeInterval(-60), t2 = Date()
        a.logSip(at: t1); a.logSip(at: t2)
        XCTAssertEqual(a.stats.today.done, 2)
        XCTAssertEqual(a.lastUndoableSip(), t2)
        a.undoLastSip()
        XCTAssertEqual(a.stats.today.done, 1)
        XCTAssertEqual(a.lastUndoableSip(), t1)
        a.undoLastSip()
        XCTAssertEqual(a.stats.today.done, 0)
        XCTAssertNil(a.lastUndoableSip())
        a.undoLastSip()   // nothing left: no-op
        XCTAssertEqual(a.stats.today.done, 0)
    }

    func testUndoIsLimitedToToday() {
        let a = app()
        a.logSip()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        XCTAssertNil(a.lastUndoableSip(now: tomorrow))
        a.undoLastSip(now: tomorrow)
        XCTAssertEqual(a.stats.today.done, 1)
    }

    func testClearingStatsDropsUndoHistory() {
        let a = app()
        a.logSip()
        a.resetStats()
        XCTAssertNil(a.lastUndoableSip())
        XCTAssertEqual(a.stats.today.done, 0)
    }
}
