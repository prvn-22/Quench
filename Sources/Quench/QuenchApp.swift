import SwiftUI
import AppKit

@main
struct QuenchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var app = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(app)
        } label: {
            Image(systemName: menuIcon)
        }
        .menuBarExtraStyle(.window)
    }

    private var menuIcon: String {
        let paused = app.scheduler.isPaused
        return (!app.settings.enabled || paused) ? "drop" : "drop.fill"
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Quench is a normal app to macOS (so it appears in the Applications page/Launchpad) but runs
    /// menu-bar-only: the Dock icon is dropped immediately and only shown while a window is open.
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        MainMenu.install()

        // `Quench --cleanup` (used by the uninstaller): remove the login item and exit.
        if CommandLine.arguments.contains("--cleanup") {
            LaunchAtLogin.set(false)
            exit(0)
        }

        // Single instance: hand over to the running copy.
        if let id = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if let other = others.first {
                other.activate()
                NSApp.terminate(nil)
                return
            }
        }

        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
            Snapshot.run(into: args[i + 1])
            return
        }

        if args.contains("--diagnose") {
            AppState.shared.start()
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                for s in NSScreen.screens { print("screen frame=\(s.frame) safeTop=\(s.safeAreaInsets.top)") }
                print("mainMenu:", NSApp.mainMenu?.items.map(\.title) ?? [], "app submenu:", NSApp.mainMenu?.items.first?.submenu?.items.map(\.title) ?? [])
                for w in NSApp.windows { print("\(type(of: w)) frame=\(w.frame) visible=\(w.isVisible) screen=\(w.screen?.frame.debugDescription ?? "none")") }
                exit(0)
            }
            return
        }

        AppState.shared.start()
        if !AppState.shared.settings.hasOnboarded {
            DispatchQueue.main.async { WindowManager.shared.showOnboarding() }
        }
    }

    // SwiftUI may swap in its own menu after launch; make sure ours is the one shown.
    func applicationDidBecomeActive(_ notification: Notification) { MainMenu.installIfNeeded() }

    @objc func showSettings() { WindowManager.shared.showSettings() }
    @objc func showAbout() { WindowManager.shared.showSettings(section: .about) }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Re-opening the app from Finder/Spotlight while it runs shows settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        WindowManager.shared.showSettings()
        return true
    }
}

