import AppKit
import SwiftUI

/// Presents the settings and onboarding windows (menu-bar apps have no default window).
final class WindowManager: NSObject, NSWindowDelegate {
    static let shared = WindowManager()
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?

    func showSettings(section: SettingsSection? = nil) {
        if let w = settingsWindow {
            if let section { AppRouter.shared.section = section }
            bringToFront(w)
            return
        }
        if let section { AppRouter.shared.section = section }
        let w = makeWindow(title: "Quench", size: NSSize(width: 820, height: 600),
                           content: SettingsView().environmentObject(AppState.shared).environmentObject(AppRouter.shared))
        w.minSize = NSSize(width: 760, height: 520)
        settingsWindow = w
        bringToFront(w)
    }

    func showOnboarding() {
        if let w = onboardingWindow { bringToFront(w); return }
        let w = makeWindow(title: "Welcome to Quench", size: NSSize(width: 560, height: 560),
                           content: OnboardingView(onFinish: { [weak self] in self?.onboardingWindow?.close() })
                               .environmentObject(AppState.shared))
        w.styleMask.remove(.resizable)
        onboardingWindow = w
        bringToFront(w)
    }

    private func makeWindow<V: View>(title: String, size: NSSize, content: V) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.title = title
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .visible
        w.isReleasedWhenClosed = false
        w.delegate = self
        w.contentView = NSHostingView(rootView: content)
        w.center()
        return w
    }

    /// Makes Quench the frontmost app (own menu bar, Dock icon) and puts the window in front.
    /// The activation-policy change takes effect asynchronously, so activation is repeated once it has.
    private func bringToFront(_ w: NSWindow) {
        NSApp.setActivationPolicy(.regular)
        MainMenu.install()
        w.makeKeyAndOrderFront(nil)
        let activate = {
            NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
            NSApp.activate(ignoringOtherApps: true)
            w.makeKeyAndOrderFront(nil)
        }
        DispatchQueue.main.async(execute: activate)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: activate)
    }

    func windowWillClose(_ notification: Notification) {
        guard let w = notification.object as? NSWindow else { return }
        if w === settingsWindow { settingsWindow = nil }
        if w === onboardingWindow {
            onboardingWindow = nil
            AppState.shared.store.update { $0.hasOnboarded = true }
        }
        // Last window closed: drop the Dock icon but keep running in the menu bar.
        if settingsWindow == nil && onboardingWindow == nil {
            DispatchQueue.main.async {
                if self.settingsWindow == nil && self.onboardingWindow == nil { NSApp.setActivationPolicy(.accessory) }
            }
        }
    }
}

enum SettingsSection: String, CaseIterable, Identifiable {
    case general = "General", schedule = "Schedule", popup = "Popup", messages = "Messages", stats = "Stats", about = "About"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .schedule: return "calendar.badge.clock"
        case .popup: return "rectangle.on.rectangle"
        case .messages: return "text.bubble"
        case .stats: return "chart.bar.xaxis"
        case .about: return "info.circle"
        }
    }
}

final class AppRouter: ObservableObject {
    static let shared = AppRouter()
    @Published var section: SettingsSection = .schedule
}
