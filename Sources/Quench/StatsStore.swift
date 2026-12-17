import Foundation

struct DayStats: Codable, Equatable {
    var shown = 0
    var done = 0
    var snoozed = 0
    var dismissed = 0

    init(shown: Int = 0, done: Int = 0, snoozed: Int = 0, dismissed: Int = 0) {
        self.shown = shown; self.done = done; self.snoozed = snoozed; self.dismissed = dismissed
    }

    // Tolerates v1 files, which have no `dismissed` key.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        shown = try c.decodeIfPresent(Int.self, forKey: .shown) ?? 0
        done = try c.decodeIfPresent(Int.self, forKey: .done) ?? 0
        snoozed = try c.decodeIfPresent(Int.self, forKey: .snoozed) ?? 0
        dismissed = try c.decodeIfPresent(Int.self, forKey: .dismissed) ?? 0
    }
}

/// Per-day counters persisted as JSON in Application Support. Keeps about two years.
final class StatsStore: ObservableObject {
    @Published private(set) var days: [String: DayStats] = [:]

    private let fileURL: URL
    private let calendar: Calendar
    static let retentionDays = 730

    init(fileURL: URL = StatsStore.defaultURL, calendar: Calendar = .current) {
        self.fileURL = fileURL
        self.calendar = calendar
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([String: DayStats].self, from: data) {
            days = decoded
        }
        prune()
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Quench/stats.json")
    }

    func key(for date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func stats(for date: Date) -> DayStats { days[key(for: date)] ?? DayStats() }
    var today: DayStats { stats(for: Date()) }

    func recordShown(at date: Date = Date()) { mutate(date) { $0.shown += 1 } }
    func recordDone(at date: Date = Date()) { mutate(date) { $0.done += 1 } }
    func recordSnoozed(at date: Date = Date()) { mutate(date) { $0.snoozed += 1 } }
    func recordDismissed(at date: Date = Date()) { mutate(date) { $0.dismissed += 1 } }

    /// Takes back one sip from the day containing `date`. Returns false if that day had none.
    @discardableResult
    func removeDone(at date: Date) -> Bool {
        guard stats(for: date).done > 0 else { return false }
        mutate(date) { $0.done -= 1 }
        return true
    }

    /// The first day that has any recorded data, if any.
    var firstTrackedDay: Date? {
        guard let k = days.keys.min() else { return nil }
        let parts = k.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    func resetAll() {
        days = [:]
        save()
    }

    /// Last `count` days ending today, oldest first.
    func recent(count: Int, now: Date = Date()) -> [(date: Date, stats: DayStats)] {
        (0..<count).reversed().compactMap { offset in
            guard let d = calendar.date(byAdding: .day, value: -offset, to: now) else { return nil }
            return (d, stats(for: d))
        }
    }

    /// Consecutive scheduled days (ending today, or yesterday if today isn't done yet) with sips >= goal.
    /// Days that aren't scheduled neither break nor extend the streak.
    func streak(settings: Settings, now: Date = Date()) -> Int {
        var count = 0
        for offset in 0..<Self.retentionDays {
            guard let d = calendar.date(byAdding: .day, value: -offset, to: now) else { break }
            if !Schedule.isScheduledDay(d, settings: settings, calendar: calendar) { continue }
            if stats(for: d).done >= settings.dailyGoal { count += 1 }
            else if offset == 0 { continue }   // today still in progress
            else { break }
        }
        return count
    }

    private func mutate(_ date: Date, _ change: (inout DayStats) -> Void) {
        var d = days[key(for: date)] ?? DayStats()
        change(&d)
        days[key(for: date)] = d
        prune()
        save()
    }

    private func prune() {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays, to: Date()) else { return }
        let cutoffKey = key(for: cutoff)
        days = days.filter { $0.key >= cutoffKey }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(days) { try? data.write(to: fileURL, options: .atomic) }
    }
}
