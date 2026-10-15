import SwiftUI
import Charts

struct StatsPane: View {
    @EnvironmentObject var app: AppState
    @State private var confirmReset = false

    var body: some View {
        let s = app.settings
        let today = app.stats.today
        let week = app.stats.recent(count: 7)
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

            Card(title: "Last 7 days") {
                Chart(week, id: \.date) { item in
                    BarMark(x: .value("Day", item.date, unit: .day), y: .value("Sips", item.stats.done))
                        .foregroundStyle(Theme.gradient).cornerRadius(5)
                    RuleMark(y: .value("Goal", s.dailyGoal))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(.secondary.opacity(0.6))
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
                .frame(height: 170)
            }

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
            Button("Clear statistics", role: .destructive) { app.stats.resetAll() }
            Button("Cancel", role: .cancel) {}
        }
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
