import AppKit
import Combine

enum FireKind { case regular, snoozed }

/// Owns the single wall-clock timer. It is armed for exactly one future instant (the next reminder)
/// and re-armed whenever settings, pause/snooze state, wake, clock, timezone or day change.
/// There is no polling: between reminders the process is fully idle.
final class Scheduler: ObservableObject {
    @Published private(set) var nextFireDate: Date?
    @Published private(set) var nextKind: FireKind = .regular
    @Published private(set) var pausedUntil: Date?
    @Published private(set) var snoozeUntil: Date?

    var onFire: ((FireKind) -> Void)?

    /// A timer that fires later than this after its target is treated as stale (e.g. woke from sleep) and dropped.
    static let staleTolerance: TimeInterval = 90

    private let store: SettingsStore
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: () -> Date
    private var skipUntil: Date?
    private var timer: DispatchSourceTimer?
    private var cancellables = Set<AnyCancellable>()

    private enum Key {
        static let paused = "quench.pausedUntil", snooze = "quench.snoozeUntil", skip = "quench.skipUntil"
    }

    init(store: SettingsStore, defaults: UserDefaults = .standard,
         calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        pausedUntil = Self.load(Key.paused, defaults)
        snoozeUntil = Self.load(Key.snooze, defaults)
        skipUntil = Self.load(Key.skip, defaults)
    }

    deinit { timer?.cancel() }

    // MARK: Lifecycle

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.publisher(for: NSWorkspace.didWakeNotification).sink { [weak self] _ in self?.rearm() }.store(in: &cancellables)
        let nc = NotificationCenter.default
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged] {
            nc.publisher(for: name).sink { [weak self] _ in self?.rearm() }.store(in: &cancellables)
        }
        store.$settings.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.rearm() }.store(in: &cancellables)
        rearm()
    }

    // MARK: User actions

    func pause(for interval: TimeInterval) {
        setPaused(now().addingTimeInterval(interval))
    }

    func pauseUntilTomorrow() {
        let t = now()
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: t)) ?? t.addingTimeInterval(86_400)
        setPaused(tomorrow)
    }

    func pauseIndefinitely() { setPaused(.distantFuture) }

    func resume() {
        pausedUntil = nil
        skipUntil = nil
        persist()
        rearm()
    }

    /// Skips the reminder that is currently next (regular or snoozed).
    func skipNext() {
        if snoozeUntil != nil {
            snoozeUntil = nil
        } else if let n = computeNext(from: now()) {
            skipUntil = n.date
        }
        persist()
        rearm()
    }

    /// Delays the next reminder by the configured snooze length. Dropped later if it lands outside the windows.
    func snooze() {
        snoozeUntil = now().addingTimeInterval(TimeInterval(store.settings.snoozeMinutes * 60))
        persist()
        rearm()
    }

    var isPaused: Bool {
        if let p = pausedUntil, p > now() { return true }
        return false
    }

    // MARK: Computation (pure given state + clock)

    func computeNext(from t: Date) -> (date: Date, kind: FireKind)? {
        let settings = store.settings
        guard settings.enabled else { return nil }
        if let s = snoozeUntil, s > t, !(pausedUntil.map { $0 > t } ?? false) { return (s, .snoozed) }
        var base = t
        if let p = pausedUntil, p > base { base = p }
        if let k = skipUntil, k > base { base = k }
        guard let n = Schedule.nextFire(after: base, settings: settings, calendar: calendar) else { return nil }
        return (n, .regular)
    }

    func rearm() {
        let t = now()
        // Drop expired one-shot state.
        if let p = pausedUntil, p <= t { pausedUntil = nil }
        if let s = snoozeUntil, s <= t { snoozeUntil = nil }
        if let k = skipUntil, k <= t { skipUntil = nil }
        persist()

        timer?.cancel()
        timer = nil
        guard let next = computeNext(from: t) else {
            nextFireDate = nil
            return
        }
        nextFireDate = next.date
        nextKind = next.kind

        let source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)   // strict: not coalesced/napped
        source.schedule(wallDeadline: .now() + max(0, next.date.timeIntervalSince(t)), leeway: .milliseconds(250))
        source.setEventHandler { [weak self] in self?.timerFired(target: next.date, kind: next.kind) }
        source.resume()
        timer = source
    }

    private func timerFired(target: Date, kind: FireKind) {
        let t = now()
        if t < target.addingTimeInterval(-1) { rearm(); return }   // defensive: never fire early
        if t.timeIntervalSince(target) > Self.staleTolerance {     // slept through it: never show a stale reminder
            if kind == .snoozed { snoozeUntil = nil }
            rearm()
            return
        }
        if kind == .snoozed {
            snoozeUntil = nil
            persist()
            if Schedule.isInWindow(t, settings: store.settings, calendar: calendar) { onFire?(.snoozed) }
        } else {
            onFire?(.regular)
        }
        rearm()   // next slot is strictly after `t`
    }

    // MARK: Persistence

    private func setPaused(_ date: Date) {
        pausedUntil = date
        snoozeUntil = nil
        persist()
        rearm()
    }

    private static func load(_ key: String, _ defaults: UserDefaults) -> Date? {
        let v = defaults.double(forKey: key)
        return v > 0 ? Date(timeIntervalSince1970: v) : nil
    }

    private func persist() {
        func save(_ d: Date?, _ key: String) {
            if let d { defaults.set(d.timeIntervalSince1970, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        save(pausedUntil, Key.paused)
        save(snoozeUntil, Key.snooze)
        save(skipUntil, Key.skip)
    }
}
