import SwiftUI

/// Observable state behind the popup card (message, sip counter, countdown progress).
final class PopupModel: ObservableObject {
    @Published var message: Message
    @Published var sips: Int
    @Published var progress: Double = 1      // 1 → 0 while the popup counts down
    @Published var showsProgress = true
    var snoozeMinutes: Int

    init(message: Message, sips: Int, snoozeMinutes: Int) {
        self.message = message
        self.sips = sips
        self.snoozeMinutes = snoozeMinutes
    }
}

struct PopupView: View {
    @ObservedObject var model: PopupModel
    var onDone: () -> Void
    var onSnooze: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(alignment: .top, spacing: 14) {
                Text(model.message.emoji)
                    .font(.system(size: 34))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Theme.gradient.opacity(0.22)))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(model.message.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .padding(.trailing, 18)   // clear of the dismiss button
                    Text(model.message.body)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        Text("💧 \(model.sips) \(model.sips == 1 ? "sip" : "sips") today")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button(action: onSnooze) {
                            Text("Snooze \(model.snoozeMinutes)m")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 11).padding(.vertical, 5)
                                .background(Capsule().fill(Color.primary.opacity(0.1)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Snooze for \(model.snoozeMinutes) minutes")
                        Button(action: onDone) {
                            Text("Done ✓")
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1).fixedSize()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 5)
                                .background(Capsule().fill(Theme.gradient))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("I had a sip")
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 14)

            if model.showsProgress {
                GeometryReader { geo in
                    Rectangle().fill(Theme.teal.opacity(0.85))
                        .frame(width: geo.size.width * max(0, min(1, model.progress)), height: 3)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color.primary.opacity(0.1)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.top, 10).padding(.trailing, 10)
            .help("Dismiss")
            .accessibilityLabel("Dismiss reminder")
        }
        .frame(width: PopupController.size.width, height: PopupController.size.height)
        .accessibilityElement(children: .contain)
    }
}
