import Foundation

/// The periods the Stats pane can summarize.
enum StatsRange: String, CaseIterable, Identifiable {
    case week, month, sixMonths, year

    var id: String { rawValue }

    var label: String {
        switch self {
        case .week: return "Week"
        case .month: return "Month"
        case .sixMonths: return "6 Months"
        case .year: return "Year"
        }
    }

    var title: String {
        switch self {
        case .week: return "Past 7 days"
        case .month: return "Past 30 days"
        case .sixMonths: return "Past 6 months"
        case .year: return "Past 12 months"
        }
    }

    var previousLabel: String {
        switch self {
        case .week: return "previous 7 days"
        case .month: return "previous 30 days"
        case .sixMonths: return "previous 6 months"
        case .year: return "previous 12 months"
        }
    }

    /// Chart granularity: one bar per day, week or month.
    var bucket: Calendar.Component {
        switch self {
        case .week, .month: return .day
        case .sixMonths: return .weekOfYear
        case .year: return .month
        }
    }

    /// Daily ranges chart raw sips; longer ranges chart the average sips per day in each bucket.
    var chartsAverage: Bool { bucket != .day }

    /// First day of the range (start of day). The range always ends today.
    func start(now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .week:
            return calendar.date(byAdding: .day, value: -6, to: today) ?? today
        case .month:
            return calendar.date(byAdding: .day, value: -29, to: today) ?? today
        case .sixMonths:
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            return calendar.date(byAdding: .weekOfYear, value: -25, to: weekStart) ?? weekStart
        case .year:
            let monthStart = calendar.dateInterval(of: .month, for: today)?.start ?? today
            return calendar.date(byAdding: .month, value: -11, to: monthStart) ?? monthStart
        }
    }
}

struct StatsBucket: Identifiable, Equatable {
    var start: Date
    var sips = 0            // every sip in the bucket
    var countedSips = 0     // sips on counted days only
    var countedDays = 0
    var id: Date { start }
    var average: Double { countedDays > 0 ? Double(countedSips) / Double(countedDays) : 0 }
}

/// Totals, averages and chart buckets for one `StatsRange`.
///
/// A day is *counted* towards averages and the goal rate when it is on or after the first tracked day,
/// and it is either a scheduled day or a day with sips. Today is counted only once its goal is met,
/// so a day still in progress never drags the numbers down (the same rule the streak uses).
struct StatsSummary {
    var range: StatsRange
    var start: Date
    var totalSips = 0
    var shown = 0
    var snoozed = 0
    var dismissed = 0
    var countedDays = 0
    var countedSips = 0
    var goalMetDays = 0
    var bestDay: (date: Date, sips: Int)?
    var longestStreak = 0
    var previousAverage: Double?
    var buckets: [StatsBucket] = []

    var averagePerDay: Double { countedDays > 0 ? Double(countedSips) / Double(countedDays) : 0 }
    var goalRate: Double { countedDays > 0 ? Double(goalMetDays) / Double(countedDays) : 0 }

    /// Change in average sips per day against the previous period of the same length, e.g. 0.12 = +12 %.
    var averageChange: Double? {
        guard let prev = previousAverage, prev > 0, countedDays > 0 else { return nil }
        return (averagePerDay - prev) / prev
    }

    init(range: StatsRange, store: StatsStore, settings: Settings, now: Date = Date(), calendar: Calendar = .current) {
        self.range = range
        let today = calendar.startOfDay(for: now)
        let start = range.start(now: now, calendar: calendar)
        self.start = start
        let firstTracked = store.firstTrackedDay.map { calendar.startOfDay(for: $0) }
        let goal = max(settings.dailyGoal, 1)

        func isCounted(_ day: Date, _ s: DayStats) -> Bool {
            guard let firstTracked, day >= firstTracked else { return false }
            guard Schedule.isScheduledDay(day, settings: settings, calendar: calendar) || s.done > 0 else { return false }
            return day < today || s.done >= goal
        }

        var streak = 0
        var day = start
        while day <= today {
            let s = store.stats(for: day)
            totalSips += s.done
            shown += s.shown
            snoozed += s.snoozed
            dismissed += s.dismissed
            if s.done > 0, s.done >= (bestDay?.sips ?? 0) { bestDay = (day, s.done) }

            let counted = isCounted(day, s)
            if counted {
                countedDays += 1
                countedSips += s.done
                if s.done >= goal { goalMetDays += 1 }
            }

            // Streaks follow `StatsStore.streak`: unscheduled days neither extend nor break a run.
            if Schedule.isScheduledDay(day, settings: settings, calendar: calendar) {
                if s.done >= goal { streak += 1; longestStreak = max(longestStreak, streak) }
                else if day < today { streak = 0 }
            }

            let bucketStart = range.bucket == .day ? day
                : (calendar.dateInterval(of: range.bucket, for: day)?.start ?? day)
            if buckets.last?.start != bucketStart { buckets.append(StatsBucket(start: bucketStart)) }
            buckets[buckets.count - 1].sips += s.done
            if counted {
                buckets[buckets.count - 1].countedDays += 1
                buckets[buckets.count - 1].countedSips += s.done
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }

        // The equally long period just before this one (all of it is in the past).
        let length = calendar.dateComponents([.day], from: start, to: today).day.map { $0 + 1 } ?? 0
        if let prevStart = calendar.date(byAdding: .day, value: -length, to: start) {
            var prevDays = 0, prevSips = 0
            var d = prevStart
            while d < start {
                let s = store.stats(for: d)
                if isCounted(d, s) { prevDays += 1; prevSips += s.done }
                guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
                d = next
            }
            if prevDays > 0 { previousAverage = Double(prevSips) / Double(prevDays) }
        }
    }
}
