import SwiftUI

struct SchedulePane: View {
    @EnvironmentObject var app: AppState

    private let dayOrder: [(label: String, weekday: Int)] =
        [("M", 2), ("T", 3), ("W", 4), ("T", 5), ("F", 6), ("S", 7), ("S", 1)]
    private let dayNames = [1: "Sunday", 2: "Monday", 3: "Tuesday", 4: "Wednesday", 5: "Thursday", 6: "Friday", 7: "Saturday"]
    private let intervalPresets = [5, 10, 15, 20, 30, 45, 60]

    var body: some View {
        let s = app.settings
        PaneScaffold(title: "Schedule", subtitle: "Choose when Quench reminds you to take a sip.") {
            summary

            Card(title: "Days") {
                HStack(spacing: 8) {
                    ForEach(dayOrder, id: \.weekday) { d in
                        let on = s.weekdays.contains(d.weekday)
                        Button {
                            app.store.update { if on { $0.weekdays.remove(d.weekday) } else { $0.weekdays.insert(d.weekday) } }
                        } label: {
                            Text(d.label).font(.system(size: 13, weight: .semibold))
                                .frame(width: 38, height: 38)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(Circle().fill(on ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.primary.opacity(0.07))))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(dayNames[d.weekday] ?? "")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                    Spacer()
                    Menu("Presets") {
                        Button("Weekdays") { app.store.update { $0.weekdays = [2, 3, 4, 5, 6] } }
                        Button("Every day") { app.store.update { $0.weekdays = [1, 2, 3, 4, 5, 6, 7] } }
                        Button("Weekends") { app.store.update { $0.weekdays = [1, 7] } }
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
                if s.weekdays.isEmpty {
                    Label("No days selected — reminders are effectively off.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
            }

            Card(title: "Time windows", footer: "A reminder fires at the start of each window and then every interval, including the end time. Overlapping windows are merged.") {
                ForEach(s.windows) { w in windowRow(w, canDelete: s.windows.count > 1) }
                HStack {
                    Button {
                        app.store.update { st in
                            let last = st.windows.last?.end ?? 8 * 60
                            let start = min(last + 60, 22 * 60)
                            st.windows.append(TimeWindow(start: start, end: min(start + 60, 1439)))
                        }
                    } label: { Label("Add window", systemImage: "plus.circle.fill") }
                    .disabled(s.windows.count >= Settings.maxWindows)
                    Spacer()
                    Menu("Presets") {
                        Button("Classic · 10–1 & 2–5 · weekdays") { apply(windows: [(600, 780), (840, 1020)], days: [2, 3, 4, 5, 6]) }
                        Button("Office · 9–1 & 2–6 · weekdays") { apply(windows: [(540, 780), (840, 1080)], days: [2, 3, 4, 5, 6]) }
                        Button("All day · 8 AM–10 PM · every day") { apply(windows: [(480, 1320)], days: Set(1...7)) }
                    }
                    .menuStyle(.borderlessButton).fixedSize()
                }
            }

            Card(title: "Frequency") {
                HStack(spacing: 8) {
                    ForEach(intervalPresets, id: \.self) { m in
                        Pill(label: m == 60 ? "1 h" : "\(m) min", selected: s.intervalMinutes == m) {
                            app.store.update { $0.intervalMinutes = m }
                        }
                    }
                }
                HStack {
                    Text("Custom").font(.system(size: 13))
                    Spacer()
                    Stepper(value: app.store.binding(\.intervalMinutes), in: 1...180) {
                        Text("Every \(s.intervalMinutes) minute\(s.intervalMinutes == 1 ? "" : "s")")
                            .font(.system(size: 13, weight: .medium)).monospacedDigit()
                    }
                }
            }
        }
    }

    private var summary: some View {
        let s = app.settings
        let per = Schedule.remindersPerDay(settings: s)
        let next = app.scheduler.nextFireDate
        return HStack(spacing: 14) {
            Image(systemName: "calendar.badge.clock").font(.system(size: 24)).foregroundStyle(.white)
                .frame(width: 48, height: 48).background(Circle().fill(Theme.gradient))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(per) reminder\(per == 1 ? "" : "s") per day").font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(next.map { "Next: \(AppState.timeString($0, now: Date()))" } ?? "Nothing scheduled")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.teal.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.teal.opacity(0.25)))
    }

    private func apply(windows: [(Int, Int)], days: Set<Int>) {
        app.store.update {
            $0.windows = windows.map { TimeWindow(start: $0.0, end: $0.1) }
            $0.weekdays = days
        }
    }

    private func windowRow(_ w: TimeWindow, canDelete: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "clock").foregroundStyle(.secondary)
            DatePicker("From", selection: timeBinding(w.id, \.start), displayedComponents: .hourAndMinute).labelsHidden()
            Text("to").foregroundStyle(.secondary)
            DatePicker("To", selection: timeBinding(w.id, \.end), displayedComponents: .hourAndMinute).labelsHidden()
            Spacer()
            Text("\(TimeFormat.clock(minutes: w.start)) – \(TimeFormat.clock(minutes: w.end))")
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            Button {
                app.store.update { $0.windows.removeAll { $0.id == w.id } }
            } label: { Image(systemName: "minus.circle.fill").foregroundStyle(.secondary) }
            .buttonStyle(.plain).disabled(!canDelete).opacity(canDelete ? 1 : 0.3)
            .accessibilityLabel("Remove window")
        }
    }

    /// Binds a window's start/end (minutes) to a Date picker, keeping end > start.
    private func timeBinding(_ id: UUID, _ keyPath: WritableKeyPath<TimeWindow, Int>) -> Binding<Date> {
        Binding(
            get: {
                let m = app.settings.windows.first { $0.id == id }?[keyPath: keyPath] ?? 0
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let m = Schedule.minuteOfDay(date, calendar: .current)
                app.store.update { st in
                    guard let i = st.windows.firstIndex(where: { $0.id == id }) else { return }
                    st.windows[i][keyPath: keyPath] = m
                    if keyPath == \TimeWindow.start, st.windows[i].end <= m { st.windows[i].end = min(m + 10, 1439) }
                    if keyPath == \TimeWindow.end, st.windows[i].start >= m { st.windows[i].start = max(m - 10, 0) }
                }
            })
    }
}
