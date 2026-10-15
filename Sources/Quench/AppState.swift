import AppKit
import Combine

/// Composition root: owns every service and wires scheduler → popup → stats.
final class AppState: ObservableObject {
    static let shared = AppState()

    let store: SettingsStore
    let stats: StatsStore
    let messages: MessageStore
    let scheduler: Scheduler
    let updates: UpdateChecker
    let popup = PopupController()
    private var cancellables = Set<AnyCancellable>()

    init(store: SettingsStore = SettingsStore(), stats: StatsStore = StatsStore(),
         messages: MessageStore = MessageStore(), updates: UpdateChecker = UpdateChecker()) {
        self.store = store
        self.stats = stats
        self.messages = messages
        self.updates = updates
        self.scheduler = Scheduler(store: store)

        // Forward child changes so menu/settings views refresh.
        [store.objectWillChange, stats.objectWillChange, scheduler.objectWillChange, updates.objectWillChange]
            .forEach { $0.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables) }

        scheduler.onFire = { [weak self] _ in self?.handleScheduledFire() }
    }

    func start() {
        syncLaunchAtLogin()
        scheduler.start()
        if store.settings.checkUpdates { updates.checkIfDue() }
    }

    var settings: Settings { store.settings }

    // MARK: Popup

    private func handleScheduledFire() {
        if settings.skipWhenLocked && ScreenState.lockedOrAsleep() { return }
        showPopup(isTest: false)
    }

    /// `isTest` popups (menu "Sip now", previews) are not counted as shown and don't schedule snoozes.
    func showPopup(isTest: Bool) {
        let msg = messages.next(settings: settings)
        if !isTest { stats.recordShown() }
        popup.show(message: msg, sips: stats.today.done, settings: settings) { [weak self] outcome in
            guard let self else { return }
            switch outcome {
            case .done:
                self.stats.recordDone()
            case .snoozed:
                self.stats.recordSnoozed()
                if !isTest { self.scheduler.snooze() }
            case .timedOut, .replaced:
                break
            }
        }
    }

    func logSip() { stats.recordDone() }

    // MARK: Login item

    func setLaunchAtLogin(_ on: Bool) {
        let actual = LaunchAtLogin.set(on)
        store.update { $0.launchAtLogin = actual }
    }

    private func syncLaunchAtLogin() {
        let actual = LaunchAtLogin.isEnabled
        if actual != settings.launchAtLogin { store.update { $0.launchAtLogin = actual } }
    }

    // MARK: Status text

    func statusLine(now: Date = Date()) -> (title: String, detail: String?) {
        guard settings.enabled else { return ("Reminders are off", "Turn them on in Settings") }
        if let p = scheduler.pausedUntil, p > now {
            if p == .distantFuture { return ("Paused", "Until you resume") }
            return ("Paused", "Until \(Self.timeString(p, now: now))")
        }
        guard let next = scheduler.nextFireDate else { return ("Nothing scheduled", "Pick days and times in Settings") }
        let mins = max(0, Int((next.timeIntervalSince(now) / 60).rounded(.up)))
        let cal = Calendar.current
        let when = Self.timeString(next, now: now)
        let prefix = scheduler.nextKind == .snoozed ? "Snoozed — back in" : "Next sip in"
        if cal.isDate(next, inSameDayAs: now) {
            return ("\(prefix) \(Self.durationString(mins))", when)
        }
        return ("Done for today", "Next: \(when)")
    }

    static func durationString(_ minutes: Int) -> String {
        if minutes < 1 { return "under a minute" }
        if minutes < 60 { return "\(minutes) min" }
        return "\(minutes / 60) h \(minutes % 60) min"
    }

    static func timeString(_ date: Date, now: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDate(date, inSameDayAs: now) ? "h:mm a" : "EEE h:mm a"
        return f.string(from: date)
    }
}
