import SwiftUI

struct MessagesPane: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        let s = app.settings
        let builtInCount = MessageStore.loadBuiltIn().count
        PaneScaffold(title: "Messages", subtitle: "A different line every time — nothing repeats until you've seen them all.") {
            Card(title: "Built-in", footer: "Casual, playful lines that ship with Quench.") {
                SettingToggle(title: "Use built-in messages", detail: "\(builtInCount) messages", isOn: app.store.binding(\.useBuiltInMessages))
            }

            Card(title: "Your messages", footer: "Add your own. Keep titles short — they get one line. \(app.messages.pool(for: s).count) messages are in rotation.") {
                if s.customMessages.isEmpty {
                    Text("No custom messages yet.").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                ForEach(s.customMessages) { m in
                    HStack(spacing: 8) {
                        TextField("💧", text: bind(m.id, \.emoji)).frame(width: 44).multilineTextAlignment(.center)
                        TextField("Title", text: bind(m.id, \.title))
                        TextField("Message", text: bind(m.id, \.body))
                        Button {
                            app.store.update { $0.customMessages.removeAll { $0.id == m.id } }
                        } label: { Image(systemName: "minus.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain).accessibilityLabel("Delete message")
                    }
                    .textFieldStyle(.roundedBorder)
                }
                HStack {
                    Button { app.store.update { $0.customMessages.append(CustomMessage()) } } label: {
                        Label("Add message", systemImage: "plus.circle.fill")
                    }
                    .disabled(s.customMessages.count >= Settings.maxCustomMessages)
                    Spacer()
                    if !s.useBuiltInMessages && app.messages.pool(for: s).isEmpty {
                        Label("Nothing in rotation — a default line is used.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private func bind(_ id: UUID, _ keyPath: WritableKeyPath<CustomMessage, String>) -> Binding<String> {
        Binding(
            get: { app.settings.customMessages.first { $0.id == id }?[keyPath: keyPath] ?? "" },
            set: { v in app.store.update { st in
                if let i = st.customMessages.firstIndex(where: { $0.id == id }) { st.customMessages[i][keyPath: keyPath] = v }
            } })
    }
}
