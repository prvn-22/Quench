import SwiftUI
import AppKit

struct PopupPane: View {
    @EnvironmentObject var app: AppState
    private let snoozePresets = [2, 5, 10, 15]

    var body: some View {
        let s = app.settings
        PaneScaffold(title: "Popup", subtitle: "How each reminder looks, sounds and behaves.") {
            previewCard

            Card(title: "Snooze") {
                HStack(spacing: 8) {
                    ForEach(snoozePresets, id: \.self) { m in
                        Pill(label: "\(m) min", selected: s.snoozeMinutes == m) { app.store.update { $0.snoozeMinutes = m } }
                    }
                }
                HStack {
                    Text("Custom").font(.system(size: 13))
                    Spacer()
                    Stepper(value: app.store.binding(\.snoozeMinutes), in: 1...60) {
                        Text("\(s.snoozeMinutes) minute\(s.snoozeMinutes == 1 ? "" : "s")")
                            .font(.system(size: 13, weight: .medium)).monospacedDigit()
                    }
                }
            }

            Card(title: "Display time", footer: "Hovering over the popup pauses its countdown.") {
                SettingToggle(title: "Keep popup until I respond", isOn: app.store.binding(\.stayUntilDismissed))
                if !s.stayUntilDismissed {
                    HStack {
                        Text("Disappears after").font(.system(size: 13))
                        Spacer()
                        Stepper(value: app.store.binding(\.popupSeconds), in: 10...60, step: 5) {
                            Text("\(s.popupSeconds) seconds").font(.system(size: 13, weight: .medium)).monospacedDigit()
                        }
                    }
                }
            }

            Card(title: "Position") {
                HStack(alignment: .top, spacing: 22) {
                    cornerGrid
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Show on").font(.system(size: 13, weight: .medium))
                        Picker("", selection: app.store.binding(\.screen)) {
                            ForEach(ScreenChoice.allCases) { Text($0.label).tag($0) }
                        }
                        .labelsHidden().pickerStyle(.radioGroup)
                    }
                    Spacer()
                }
            }

            Card(title: "Sound") {
                HStack {
                    Picker("Sound", selection: app.store.binding(\.sound)) {
                        ForEach(SoundChoice.allCases) { Text($0.label).tag($0) }
                    }
                    .frame(maxWidth: 220)
                    Button {
                        if s.sound != .none { NSSound(named: NSSound.Name(s.sound.rawValue))?.play() }
                    } label: { Label("Play", systemImage: "speaker.wave.2.fill") }
                    .disabled(s.sound == .none)
                    Spacer()
                }
            }
        }
    }

    private var previewCard: some View {
        let model = PopupModel(message: Message(emoji: "🐪", title: "Camel mode: ON", body: "Top up the tank, champ."),
                               sips: app.stats.today.done, snoozeMinutes: app.settings.snoozeMinutes)
        model.progress = 0.65
        return VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.38, green: 0.30, blue: 0.82), Color(red: 0.95, green: 0.55, blue: 0.45)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                PopupView(model: model, onDone: {}, onSnooze: {}, onDismiss: {})
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
                    .allowsHitTesting(false)
            }
            .frame(height: 170)
            HStack {
                Text("Live preview").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { app.showPopup(isTest: true) } label: { Label("Show test popup", systemImage: "play.fill") }
            }
        }
    }

    private var cornerGrid: some View {
        let s = app.settings
        return ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)).frame(width: 150, height: 96)
            RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15)).frame(width: 150, height: 96)
            VStack {
                HStack { cornerButton(.topLeft, s); Spacer(); cornerButton(.topRight, s) }
                Spacer()
                HStack { cornerButton(.bottomLeft, s); Spacer(); cornerButton(.bottomRight, s) }
            }
            .padding(8).frame(width: 150, height: 96)
        }
    }

    private func cornerButton(_ c: PopupCorner, _ s: Settings) -> some View {
        Button { app.store.update { $0.corner = c } } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(s.corner == c ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.primary.opacity(0.18)))
                .frame(width: 38, height: 22)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(c.label)
        .accessibilityAddTraits(s.corner == c ? .isSelected : [])
    }
}
