import AppKit
import SwiftUI

/// Developer tool: `Quench --snapshot <dir>` renders every screen into PNGs (with demo data) and quits.
/// Uses an isolated settings suite and a temp stats file, so a real install is never touched.
enum Snapshot {
    private static var retained: [NSWindow] = []

    static func run(into dir: String) {
        let out = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        let suite = "quench.snapshot"
        UserDefaults().removePersistentDomain(forName: suite)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("quench-snap-\(UUID().uuidString).json")
        let app = AppState(store: SettingsStore(defaults: UserDefaults(suiteName: suite)!),
                           stats: StatsStore(fileURL: tmp),
                           messages: MessageStore(defaults: UserDefaults(suiteName: suite)!),
                           updates: UpdateChecker(defaults: UserDefaults(suiteName: suite)!))
        // Demo data: a believable week.
        let cal = Calendar.current
        for (offset, n) in [(6, 12), (5, 16), (4, 15), (3, 9), (2, 18), (1, 15), (0, 7)] {
            let d = cal.date(byAdding: .day, value: -offset, to: Date())!
            for _ in 0..<n { app.stats.recordShown(at: d); app.stats.recordDone(at: d) }
        }
        app.stats.recordSnoozed()
        app.scheduler.rearm()

        let router = AppRouter()
        var jobs: [(String, NSSize, AnyView)] = []
        for section in SettingsSection.allCases {
            let r = AppRouter(); r.section = section
            jobs.append(("settings-\(section.rawValue.lowercased())", NSSize(width: 820, height: 760),
                         AnyView(SettingsView().environmentObject(app).environmentObject(r))))
        }
        for step in 0..<3 {
            jobs.append(("onboarding-\(step + 1)", NSSize(width: 560, height: 560),
                         AnyView(OnboardingView(onFinish: {}, step: step).environmentObject(app))))
        }
        jobs.append(("menubar", NSSize(width: 300, height: 360), AnyView(MenuBarView().environmentObject(app).background(Color(nsColor: .windowBackgroundColor)))))

        let popupModel = PopupModel(message: Message(emoji: "🐪", title: "Camel mode: ON", body: "Top up the tank, champ."),
                                    sips: 7, snoozeMinutes: 5)
        popupModel.progress = 0.62
        jobs.append(("popup", NSSize(width: 460, height: 190),
                     AnyView(ZStack {
                         LinearGradient(colors: [Color(red: 0.38, green: 0.30, blue: 0.82), Color(red: 0.95, green: 0.55, blue: 0.45)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing)
                         PopupView(model: popupModel, onDone: {}, onSnooze: {})
                             .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                             .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                     })))
        _ = router
        process(jobs[...], out: out)
    }

    private static func process(_ jobs: ArraySlice<(String, NSSize, AnyView)>, out: URL) {
        guard let job = jobs.first else {
            print("snapshots written to \(out.path)")
            NSApp.terminate(nil)
            return
        }
        let (name, size, view) = job
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.contentView = NSHostingView(rootView: view)
        w.setFrameOrigin(NSPoint(x: 80, y: 80))
        w.orderFrontRegardless()
        retained.append(w)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            if let cv = w.contentView, let rep = cv.bitmapImageRepForCachingDisplay(in: cv.bounds) {
                cv.cacheDisplay(in: cv.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: out.appendingPathComponent("\(name).png"))
                }
            }
            w.orderOut(nil)
            process(jobs.dropFirst(), out: out)
        }
    }
}
