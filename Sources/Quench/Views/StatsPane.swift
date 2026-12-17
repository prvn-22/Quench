import SwiftUI
import Charts

struct StatsPane: View {
    @EnvironmentObject var app: AppState
    @State private var confirmReset = false
    @State private var range: StatsRange

    init(range: StatsRange = .week) { _range = State(initialValue: range) }

    var body: some View {
        let s = app.settings
        let today = app.stats.today
        let streak = app.stats.streak(settings: s)
        let progress = min(1, Double(today.done) / Double(max(s.dailyGoal, 1)))

        PaneScaffold(title: "Stats", subtitle: "A gentle look at your hydration habit.") {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.08), lineWidth: 12)
                    Circle().trim(from: 0, to: progress)
                        .stroke(Theme.gradient, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(today.done)").font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                        Text("of \(s.dailyGoal)").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 120, height: 120)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(today.done) of \(s.dailyGoal) sips today")

                VStack(spacing: 10) {
                    stat("🔥", "\(streak)", "day streak")
                    stat("🔔", "\(today.shown)", "reminders today")
                    stat("⏰", "\(today.snoozed)", "snoozed today")
                }
            }

            historyCard(settings: s)

            Card(title: "Daily goal") {
                HStack {
                    Text("Sips per day").font(.system(size: 13))
                    Spacer()
                    Stepper(value: app.store.binding(\.dailyGoal), in: 1...100) {
                        Text("\(s.dailyGoal) sips").font(.system(size: 13, weight: .medium)).monospacedDigit()
                    }
                }
                Divider()
                HStack {
                    Text("Clear statistics").font(.system(size: 13))
                    Spacer()
                    Button("Clear…", role: .destructive) { confirmReset = true }
                }
            }
        }
        .confirmationDialog("Clear all statistics?", isPresented: $confirmReset) {
            Button("Clear statistics", role: .destructive) { app.resetStats() }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: History

    private func historyCard(settings s: Settings) -> some View {
        let summary = StatsSummary(range: range, store: app.stats, settings: s)
        return Card(title: "History",
                    footer: "Averages and goal days count your scheduled days, plus any other day you sipped. Today joins in once you reach your goal.") {
            HStack {
                Text(range.title).font(.system(size: 13, weight: .semibold))
                Spacer()
                Picker("Range", selection: $range) {
                    ForEach(StatsRange.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden().pickerStyle(.segmented).fixedSize()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                tile("Total sips", "\(summary.totalSips)", nil)
                tile("Average per day", Self.decimal(summary.averagePerDay), changeText(summary), changeColor(summary))
                tile("Goal met", summary.countedDays > 0 ? "\(Int((summary.goalRate * 100).rounded())) %" : "—",
                     "\(summary.goalMetDays) of \(summary.countedDays) days")
                tile("Best day", summary.bestDay.map { "\($0.sips)" } ?? "—",
                     summary.bestDay.map { $0.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) })
                tile("Longest streak", "\(summary.longestStreak)", summary.longestStreak == 1 ? "day" : "days")
                tile("Reminders", "\(summary.shown)", "\(summary.snoozed) snoozed · \(summary.dismissed) dismissed")
            }

            chart(summary, goal: s.dailyGoal)
                .frame(height: 180)
        }
    }

    @ViewBuilder
    private func chart(_ summary: StatsSummary, goal: Int) -> some View {
        let unit = summary.range.bucket
        let yLabel = summary.range.chartsAverage ? "Average sips per day" : "Sips"
        Chart {
            ForEach(summary.buckets) { b in
                BarMark(x: .value("Date", b.start, unit: unit),
                        y: .value(yLabel, summary.range.chartsAverage ? b.average : Double(b.sips)))
                    .foregroundStyle(Theme.gradient)
                    .cornerRadius(summary.range == .month || summary.range == .sixMonths ? 2 : 5)
            }
            RuleMark(y: .value("Goal", goal))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(.secondary.opacity(0.6))
                .annotation(position: .top, alignment: .trailing) {
                    Text("Goal \(goal)").font(.caption2).foregroundStyle(.secondary)
                }
        }
        .chartYAxisLabel(yLabel)
        .chartXAxis {
            switch summary.range {
            case .week:
                AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) }
            case .month:
                // Weekly ticks that stop well short of the right edge, so the last label is never clipped.
                AxisMarks(values: (0..<4).compactMap { Calendar.current.date(byAdding: .day, value: 2 + 7 * $0, to: summary.start) }) { _ in
                    AxisGridLine(); AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            case .sixMonths:
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisGridLine(); AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            case .year:
                AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) }
            }
        }
        .accessibilityLabel("\(summary.range.title) chart")
    }

    private func tile(_ label: String, _ value: String, _ detail: String?, _ detailColor: Color = .secondary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1)
            Text(detail ?? " ").font(.system(size: 11)).foregroundStyle(detailColor).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.04)))
        .accessibilityElement(children: .combine)
    }

    private func changeText(_ summary: StatsSummary) -> String? {
        guard let change = summary.averageChange else { return "sips" }
        let pct = Int((abs(change) * 100).rounded())
        if pct == 0 { return "same as \(summary.range.previousLabel)" }
        return "\(change > 0 ? "▲" : "▼") \(pct) % vs \(summary.range.previousLabel)"
    }

    private func changeColor(_ summary: StatsSummary) -> Color {
        guard let change = summary.averageChange, Int((abs(change) * 100).rounded()) > 0 else { return .secondary }
        return change > 0 ? Theme.teal : .orange
    }

    static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    private func stat(_ emoji: String, _ value: String, _ label: String) -> some View {
        HStack(spacing: 12) {
            Text(emoji).font(.system(size: 20))
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).monospacedDigit().frame(minWidth: 28, alignment: .leading)
            Text(label).foregroundStyle(.secondary).font(.system(size: 13))
            Spacer()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
    }
}
