import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var app: AppState
    var onFinish: () -> Void
    @State var step = 0
    @State private var preset = 0

    private let presets: [(name: String, detail: String, windows: [(Int, Int)], days: Set<Int>)] = [
        ("Classic", "10 AM–1 PM and 2–5 PM, weekdays", [(600, 780), (840, 1020)], [2, 3, 4, 5, 6]),
        ("Office", "9 AM–1 PM and 2–6 PM, weekdays", [(540, 780), (840, 1080)], [2, 3, 4, 5, 6]),
        ("All day", "8 AM–10 PM, every day", [(480, 1320)], Set(1...7)),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case 0: welcome
                case 1: schedule
                default: finish
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)

            HStack {
                if step > 0 { Button("Back") { withAnimation { step -= 1 } } }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<3) { i in
                        Circle().fill(i == step ? Theme.teal : Color.primary.opacity(0.15)).frame(width: 7, height: 7)
                    }
                }
                Spacer()
                Button(step == 2 ? "Start Quenching" : "Continue") {
                    if step == 2 { onFinish() } else { withAnimation { step += 1 } }
                }
                .buttonStyle(.borderedProminent).tint(Theme.teal).controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 28).padding(.vertical, 20)
        }
        .frame(width: 560, height: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var welcome: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 128, height: 128)
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
            Text("Welcome to Quench").font(.system(size: 30, weight: .bold, design: .rounded))
            Text("A friendly nudge to take a small sip of water,\nright when you need it — and never when you don't.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 10) {
                feature("clock.badge.checkmark", "Your schedule", "Pick days, hours and how often.")
                feature("text.bubble", "Never boring", "Over a hundred casual lines, never repeated back-to-back.")
                feature("pause.circle", "Always in control", "Snooze or pause from the menu bar in a click.")
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 50).padding(.top, 20)
    }

    private func feature(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(Theme.teal).frame(width: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    private var schedule: some View {
        VStack(spacing: 14) {
            Text("When should we remind you?").font(.system(size: 24, weight: .bold, design: .rounded)).padding(.top, 30)
            Text("Pick a starting point. You can fine-tune everything later in Settings.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ForEach(presets.indices, id: \.self) { i in
                    Button {
                        preset = i
                        let p = presets[i]
                        app.store.update { $0.windows = p.windows.map { TimeWindow(start: $0.0, end: $0.1) }; $0.weekdays = p.days }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(presets[i].name).font(.system(size: 14, weight: .semibold))
                                Text(presets[i].detail).font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: preset == i ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(preset == i ? Theme.teal : Color.secondary).font(.system(size: 18))
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(preset == i ? Theme.teal.opacity(0.12) : Color.primary.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(preset == i ? Theme.teal.opacity(0.6) : Color.clear, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 40)

            VStack(spacing: 8) {
                Text("How often?").font(.system(size: 13, weight: .semibold))
                HStack(spacing: 8) {
                    ForEach([10, 15, 20, 30, 60], id: \.self) { m in
                        Pill(label: m == 60 ? "1 h" : "\(m) min", selected: app.settings.intervalMinutes == m) {
                            app.store.update { $0.intervalMinutes = m }
                        }
                    }
                }
            }
            .padding(.top, 6)
            Spacer()
        }
    }

    private var finish: some View {
        VStack(spacing: 16) {
            Text("💧").font(.system(size: 64)).padding(.top, 36)
            Text("You're all set").font(.system(size: 26, weight: .bold, design: .rounded))
            Text("Quench lives in your menu bar. Here's what a reminder looks like:")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button { app.showPopup(isTest: true) } label: { Label("Show me a reminder", systemImage: "play.fill") }
                .controlSize(.large)

            SettingToggle(title: "Open Quench at login", detail: "So you never have to remember to start it.", isOn: Binding(get: { app.settings.launchAtLogin }, set: { app.setLaunchAtLogin($0) }))
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
            .padding(.horizontal, 50).padding(.top, 8)
            Spacer()
        }
    }
}
