import Foundation

/// Pure scheduling logic. No timers, no UI — everything here is deterministic and unit-tested.
enum Schedule {
    static let graceMinutes = 2

    static func minuteOfDay(_ date: Date, calendar: Calendar) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// All reminder times on the calendar day containing `day` (empty if that weekday is disabled).
    static func slots(on day: Date, settings: Settings, calendar: Calendar) -> [Date] {
        guard settings.enabled,
              settings.weekdays.contains(calendar.component(.weekday, from: day)) else { return [] }
        let interval = max(settings.intervalMinutes, 1)
        var result: [Date] = []
        for w in settings.windows {
            for t in stride(from: w.start, through: w.end, by: interval) {
                if let d = calendar.date(bySettingHour: t / 60, minute: t % 60, second: 0, of: day) {
                    result.append(d)
                }
            }
        }
        return result.sorted()
    }

    /// First reminder strictly after `date`, looking up to 8 days ahead. `nil` if nothing is scheduled.
    static func nextFire(after date: Date, settings: Settings, calendar: Calendar = .current) -> Date? {
        guard settings.enabled else { return nil }
        let startOfToday = calendar.startOfDay(for: date)
        for offset in 0...8 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            if let hit = slots(on: day, settings: settings, calendar: calendar).first(where: { $0 > date }) {
                return hit
            }
        }
        return nil
    }

    /// True when `date` falls inside an enabled weekday's window (plus a small grace after the end).
    static func isInWindow(_ date: Date, settings: Settings, calendar: Calendar = .current, grace: Int = graceMinutes) -> Bool {
        guard settings.enabled, settings.weekdays.contains(calendar.component(.weekday, from: date)) else { return false }
        let m = minuteOfDay(date, calendar: calendar)
        return settings.windows.contains { m >= $0.start && m <= $0.end + grace }
    }

    static func remindersPerDay(settings: Settings) -> Int {
        let interval = max(settings.intervalMinutes, 1)
        return settings.windows.reduce(0) { $0 + ($1.end - $1.start) / interval + 1 }
    }

    static func isScheduledDay(_ date: Date, settings: Settings, calendar: Calendar = .current) -> Bool {
        settings.weekdays.contains(calendar.component(.weekday, from: date))
    }
}

enum TimeFormat {
    static func clock(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        let suffix = h >= 12 ? "PM" : "AM"
        let h12 = h % 12 == 0 ? 12 : h % 12
        return String(format: "%d:%02d %@", h12, m, suffix)
    }
}
