import XCTest
@testable import Quench

final class ScheduleTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    /// 2026-10-12 is a Monday.
    private func date(_ d: Int, _ h: Int, _ m: Int, month: Int = 10, year: Int = 2026) -> Date {
        cal.date(from: DateComponents(year: year, month: month, day: d, hour: h, minute: m))!
    }

    private func hm(_ date: Date) -> String {
        let c = cal.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    func testDefaultDayHas38Slots() {
        let s = Settings()
        XCTAssertEqual(Schedule.slots(on: date(12, 0, 0), settings: s, calendar: cal).count, 38)
        XCTAssertEqual(Schedule.remindersPerDay(settings: s), 38)
    }

    func testWindowEndsAreInclusiveAndLunchGapExists() {
        let times = Schedule.slots(on: date(12, 0, 0), settings: Settings(), calendar: cal).map(hm)
        XCTAssertTrue(times.contains("10:00"))
        XCTAssertTrue(times.contains("13:00"))
        XCTAssertTrue(times.contains("14:00"))
        XCTAssertTrue(times.contains("17:00"))
        XCTAssertFalse(times.contains("13:10"))
        XCTAssertFalse(times.contains("17:10"))
        XCTAssertFalse(times.contains("09:50"))
    }

    func testNextFireWalksSlots() {
        let s = Settings()
        XCTAssertEqual(hm(Schedule.nextFire(after: date(12, 9, 0), settings: s, calendar: cal)!), "10:00")
        XCTAssertEqual(hm(Schedule.nextFire(after: date(12, 10, 0), settings: s, calendar: cal)!), "10:10")  // strictly after
        XCTAssertEqual(hm(Schedule.nextFire(after: date(12, 12, 50), settings: s, calendar: cal)!), "13:00")
        XCTAssertEqual(hm(Schedule.nextFire(after: date(12, 13, 0), settings: s, calendar: cal)!), "14:00")
        XCTAssertEqual(hm(Schedule.nextFire(after: date(12, 13, 1), settings: s, calendar: cal)!), "14:00")
    }

    func testFridayEveningRollsToMonday() {
        let s = Settings()
        let friday = date(16, 17, 0)
        let next = Schedule.nextFire(after: friday, settings: s, calendar: cal)!
        XCTAssertEqual(cal.component(.weekday, from: next), 2)   // Monday
        XCTAssertEqual(hm(next), "10:00")
        let saturday = date(17, 12, 0)
        XCTAssertEqual(cal.component(.weekday, from: Schedule.nextFire(after: saturday, settings: s, calendar: cal)!), 2)
    }

    func testIntervalChangeReshapesSlots() {
        var s = Settings()
        s.intervalMinutes = 15
        let times = Schedule.slots(on: date(12, 0, 0), settings: s, calendar: cal).map(hm)
        XCTAssertEqual(Array(times.prefix(3)), ["10:00", "10:15", "10:30"])
        XCTAssertTrue(times.contains("13:00"))
        XCTAssertEqual(Schedule.remindersPerDay(settings: s), 13 + 13)
    }

    func testDisabledOrNoDaysOrNoWindowsYieldNothing() {
        var s = Settings(); s.enabled = false
        XCTAssertNil(Schedule.nextFire(after: date(12, 9, 0), settings: s, calendar: cal))
        s = Settings(); s.weekdays = []
        XCTAssertNil(Schedule.nextFire(after: date(12, 9, 0), settings: s, calendar: cal))
        s = Settings(); s.windows = []
        XCTAssertNil(Schedule.nextFire(after: date(12, 9, 0), settings: s, calendar: cal))
    }

    func testIsInWindowHonoursGraceAndWeekend() {
        let s = Settings()
        XCTAssertTrue(Schedule.isInWindow(date(12, 13, 2), settings: s, calendar: cal))     // 2 min grace
        XCTAssertFalse(Schedule.isInWindow(date(12, 13, 3), settings: s, calendar: cal))
        XCTAssertFalse(Schedule.isInWindow(date(12, 13, 30), settings: s, calendar: cal))   // lunch gap
        XCTAssertFalse(Schedule.isInWindow(date(12, 9, 59), settings: s, calendar: cal))
        XCTAssertTrue(Schedule.isInWindow(date(12, 10, 0), settings: s, calendar: cal))
        XCTAssertFalse(Schedule.isInWindow(date(17, 11, 0), settings: s, calendar: cal))    // Saturday
    }

    func testDaylightSavingDayKeepsWallClockTimes() {
        var s = Settings()
        s.weekdays = Set(1...7)
        // 2026-11-01 is the US fall-back day (25 hours long).
        let times = Schedule.slots(on: date(1, 0, 0, month: 11), settings: s, calendar: cal).map(hm)
        XCTAssertEqual(times.count, 38)
        XCTAssertEqual(times.first, "10:00")
        XCTAssertEqual(times.last, "17:00")
    }

    func testSingleMinuteIntervalStillTerminates() {
        var s = Settings()
        s.intervalMinutes = 1
        XCTAssertEqual(Schedule.remindersPerDay(settings: s), 181 + 181)
        XCTAssertNotNil(Schedule.nextFire(after: date(12, 9, 0), settings: s, calendar: cal))
    }

    func testTimeFormat() {
        XCTAssertEqual(TimeFormat.clock(minutes: 0), "12:00 AM")
        XCTAssertEqual(TimeFormat.clock(minutes: 13 * 60 + 5), "1:05 PM")
        XCTAssertEqual(TimeFormat.clock(minutes: 12 * 60), "12:00 PM")
    }
}
