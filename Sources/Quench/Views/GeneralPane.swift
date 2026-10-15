import SwiftUI

struct GeneralPane: View {
    @EnvironmentObject var app: AppState
    @State private var confirmReset = false

    var body: some View {
        PaneScaffold(title: "General", subtitle: "Turn Quench on or off and choose how it behaves on your Mac.") {
            Card(title: "Reminders") {
                SettingToggle(title: "Enable reminders", detail: "Master switch. Your schedule is kept when off.", isOn: app.store.binding(\.enabled))

                if app.scheduler.isPaused {
                    Divider()
                    HStack {
                        Label(app.statusLine().detail.map { "Paused · \($0.lowercased())" } ?? "Paused", systemImage: "pause.circle.fill")
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Resume") { app.scheduler.resume() }
                    }
                } else if app.settings.enabled {
                    Divider()
                    HStack {
                        Text("Pause for").font(.system(size: 13))
                        Spacer()
                        Button("30 min") { app.scheduler.pause(for: 1800) }
                        Button("1 hour") { app.scheduler.pause(for: 3600) }
                        Button("2 hours") { app.scheduler.pause(for: 7200) }
                        Button("Until tomorrow") { app.scheduler.pauseUntilTomorrow() }
                    }
                }
            }

            Card(title: "System") {
                SettingToggle(title: "Open Quench at login", detail: "Starts quietly in the menu bar.", isOn: Binding(get: { app.settings.launchAtLogin }, set: { app.setLaunchAtLogin($0) }))
                Divider()
                SettingToggle(title: "Skip when screen is locked or asleep", detail: "Missed reminders are never shown late.", isOn: app.store.binding(\.skipWhenLocked))
                Divider()
                SettingToggle(title: "Check for updates", detail: "Once a day via GitHub. Nothing is installed automatically.", isOn: app.store.binding(\.checkUpdates))
            }

            Card(title: "Reset") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore default settings").font(.system(size: 13, weight: .medium))
                        Text("Schedule, popup and message options. Your stats are kept.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset…", role: .destructive) { confirmReset = true }
                }
            }
        }
        .confirmationDialog("Restore default settings?", isPresented: $confirmReset) {
            Button("Restore defaults", role: .destructive) { app.store.reset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This resets your schedule, popup and message settings.")
        }
    }
}
