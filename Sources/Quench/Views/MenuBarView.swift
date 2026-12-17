import SwiftUI
import AppKit

struct MenuBarView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { context in
            content(now: context.date)
        }
        .frame(width: 300)
    }

    private func content(now: Date) -> some View {
        let status = app.statusLine(now: now)
        let goal = app.settings.dailyGoal
        let done = app.stats.today.done
        let paused = app.scheduler.isPaused

        return VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Theme.gradient).frame(width: 40, height: 40)
                    Image(systemName: paused || !app.settings.enabled ? "pause.fill" : "drop.fill")
                        .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(status.title).font(.system(size: 14, weight: .semibold, design: .rounded))
                    if let d = status.detail { Text(d).font(.system(size: 12)).foregroundStyle(.secondary) }
                }
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)

            // Progress
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("💧 \(done) of \(goal) sips today").font(.system(size: 12, weight: .medium))
                    Spacer()
                    let streak = app.stats.streak(settings: app.settings, now: now)
                    if streak > 0 { Text("🔥 \(streak)-day streak").font(.system(size: 11)).foregroundStyle(.secondary) }
                }
                ProgressView(value: min(Double(done), Double(goal)), total: Double(max(goal, 1)))
                    .tint(Theme.teal)
            }
            .padding(.horizontal, 16).padding(.bottom, 12)

            Divider()

            VStack(spacing: 2) {
                if paused {
                    MenuRow(symbol: "play.fill", title: "Resume reminders") { app.scheduler.resume(); dismiss() }
                } else if app.settings.enabled {
                    PauseRow()
                } else {
                    MenuRow(symbol: "power", title: "Turn reminders on") {
                        app.store.update { $0.enabled = true }; dismiss()
                    }
                }
                MenuRow(symbol: "drop", title: "Sip now") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { app.showPopup(isTest: true) } }
                MenuRow(symbol: "plus.circle", title: "Log a sip") { app.logSip() }
                if let last = app.lastUndoableSip(now: now) {
                    MenuRow(symbol: "arrow.uturn.backward", title: "Undo last sip",
                            detail: Self.sipTime.string(from: last)) { app.undoLastSip() }
                }
                if app.settings.enabled && !paused && app.scheduler.nextFireDate != nil {
                    MenuRow(symbol: "forward.end", title: "Skip next reminder") { app.scheduler.skipNext() }
                }
            }
            .padding(6)

            Divider()

            VStack(spacing: 2) {
                if app.updates.updateAvailable, let v = app.updates.latestVersion {
                    MenuRow(symbol: "arrow.down.circle.fill", title: "Update available — v\(v)", tint: Theme.teal) {
                        NSWorkspace.shared.open(app.updates.releaseURL ?? AppInfo.repoURL); dismiss()
                    }
                }
                MenuRow(symbol: "gearshape", title: "Settings…", shortcut: "⌘,") {
                    dismiss(); WindowManager.shared.showSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
                MenuRow(symbol: "power.circle", title: "Quit Quench", shortcut: "⌘Q") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .padding(6)
        }
    }

    private func dismiss() { NSApp.keyWindow?.orderOut(nil) }

    private static let sipTime: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()
}

private struct PauseRow: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "pause.circle").frame(width: 18).foregroundStyle(.secondary)
                Text("Pause reminders").font(.system(size: 13))
            }
            HStack(spacing: 6) {
                chip("30m") { app.scheduler.pause(for: 30 * 60) }
                chip("1h") { app.scheduler.pause(for: 3600) }
                chip("2h") { app.scheduler.pause(for: 7200) }
                chip("Tomorrow") { app.scheduler.pauseUntilTomorrow() }
            }
            .padding(.leading, 28)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
    }

    private func chip(_ label: String, action: @escaping () -> Void) -> some View {
        Button {
            action(); NSApp.keyWindow?.orderOut(nil)
        } label: {
            Text(label).font(.system(size: 11, weight: .medium)).lineLimit(1).fixedSize()
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.09)))
        }
        .buttonStyle(.plain)
    }
}

struct MenuRow: View {
    var symbol: String
    var title: String
    var detail: String? = nil
    var shortcut: String? = nil
    var tint: Color? = nil
    var action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(tint ?? .secondary)
                Text(title).font(.system(size: 13)).foregroundStyle(tint ?? .primary)
                Spacer()
                if let detail { Text(detail).font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit() }
                if let shortcut { Text(shortcut).font(.system(size: 12)).foregroundStyle(.tertiary) }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 6).fill(hover ? Color.primary.opacity(0.08) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
