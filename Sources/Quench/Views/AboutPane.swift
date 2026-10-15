import SwiftUI

struct AboutPane: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 120, height: 120)
                .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
            Text("Quench").font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Version \(AppInfo.version)").foregroundStyle(.secondary)
            Text("Tiny, friendly reminders to take a sip of water.\nFree and open source under the MIT license.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).font(.system(size: 13))

            HStack(spacing: 10) {
                Button { NSWorkspace.shared.open(AppInfo.repoURL) } label: { Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right") }
                Button { NSWorkspace.shared.open(AppInfo.repoURL.appendingPathComponent("issues")) } label: { Label("Report an issue", systemImage: "ladybug") }
            }
            .padding(.top, 4)

            VStack(spacing: 6) {
                if app.updates.isChecking {
                    ProgressView().controlSize(.small)
                } else if app.updates.updateAvailable, let v = app.updates.latestVersion {
                    Button { NSWorkspace.shared.open(app.updates.releaseURL ?? AppInfo.repoURL) } label: {
                        Label("Version \(v) is available", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.teal)
                } else {
                    Button("Check for updates") { app.updates.check() }
                    if app.updates.lastCheckFailed {
                        Text("Couldn't reach GitHub.").font(.caption).foregroundStyle(.secondary)
                    } else if app.updates.latestVersion != nil {
                        Text("You're up to date.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(minHeight: 50)
            Spacer()
            Text("Drink water. Be kind to yourself. 💧").font(.caption).foregroundStyle(.tertiary).padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
    }
}
