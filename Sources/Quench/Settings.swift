import Foundation
import SwiftUI

/// A reminder window in minutes since midnight. `end` is inclusive (a reminder fires exactly at `end`).
struct TimeWindow: Codable, Equatable, Identifiable {
    var id = UUID()
    var start: Int
    var end: Int
}

enum PopupCorner: String, Codable, CaseIterable, Identifiable {
    case topRight, topLeft, bottomRight, bottomLeft
    var id: String { rawValue }
    var label: String {
        switch self {
        case .topRight: return "Top right"
        case .topLeft: return "Top left"
        case .bottomRight: return "Bottom right"
        case .bottomLeft: return "Bottom left"
        }
    }
    var isLeft: Bool { self == .topLeft || self == .bottomLeft }
    var isTop: Bool { self == .topRight || self == .topLeft }
}

enum ScreenChoice: String, Codable, CaseIterable, Identifiable {
    case main, cursor
    var id: String { rawValue }
    var label: String { self == .main ? "Main display" : "Display with cursor" }
}

enum SoundChoice: String, Codable, CaseIterable, Identifiable {
    case none, pop = "Pop", glass = "Glass", ping = "Ping", tink = "Tink"
    var id: String { rawValue }
    var label: String { self == .none ? "None" : rawValue }
}

struct CustomMessage: Codable, Equatable, Identifiable {
    var id = UUID()
    var emoji = "💧"
    var title = ""
    var body = ""
}

struct Settings: Codable, Equatable {
    var enabled = true
    /// Calendar weekday numbers: 1 = Sunday ... 7 = Saturday.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var windows: [TimeWindow] = Settings.defaultWindows
    var intervalMinutes = 10
    var snoozeMinutes = 5
    var popupSeconds = 25
    var stayUntilDismissed = false
    var corner: PopupCorner = .topRight
    var screen: ScreenChoice = .main
    var sound: SoundChoice = .pop
    var skipWhenLocked = true
    var dailyGoal = 15
    var useBuiltInMessages = true
    var customMessages: [CustomMessage] = []
    var launchAtLogin = false
    var checkUpdates = true
    var hasOnboarded = false

    static var defaultWindows: [TimeWindow] {
        [TimeWindow(start: 10 * 60, end: 13 * 60), TimeWindow(start: 14 * 60, end: 17 * 60)]
    }

    init() {}

    /// Forward-compatible decoding: any missing key falls back to its default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        weekdays = try c.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? d.weekdays
        windows = try c.decodeIfPresent([TimeWindow].self, forKey: .windows) ?? d.windows
        intervalMinutes = try c.decodeIfPresent(Int.self, forKey: .intervalMinutes) ?? d.intervalMinutes
        snoozeMinutes = try c.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? d.snoozeMinutes
        popupSeconds = try c.decodeIfPresent(Int.self, forKey: .popupSeconds) ?? d.popupSeconds
        stayUntilDismissed = try c.decodeIfPresent(Bool.self, forKey: .stayUntilDismissed) ?? d.stayUntilDismissed
        corner = try c.decodeIfPresent(PopupCorner.self, forKey: .corner) ?? d.corner
        screen = try c.decodeIfPresent(ScreenChoice.self, forKey: .screen) ?? d.screen
        sound = try c.decodeIfPresent(SoundChoice.self, forKey: .sound) ?? d.sound
        skipWhenLocked = try c.decodeIfPresent(Bool.self, forKey: .skipWhenLocked) ?? d.skipWhenLocked
        dailyGoal = try c.decodeIfPresent(Int.self, forKey: .dailyGoal) ?? d.dailyGoal
        useBuiltInMessages = try c.decodeIfPresent(Bool.self, forKey: .useBuiltInMessages) ?? d.useBuiltInMessages
        customMessages = try c.decodeIfPresent([CustomMessage].self, forKey: .customMessages) ?? d.customMessages
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? d.launchAtLogin
        checkUpdates = try c.decodeIfPresent(Bool.self, forKey: .checkUpdates) ?? d.checkUpdates
        hasOnboarded = try c.decodeIfPresent(Bool.self, forKey: .hasOnboarded) ?? d.hasOnboarded
    }

    static let maxWindows = 4
    static let maxCustomMessages = 50

    /// Clamps ranges, drops invalid windows, sorts and merges overlapping ones.
    func validated() -> Settings {
        var s = self
        s.intervalMinutes = min(max(s.intervalMinutes, 1), 180)
        s.snoozeMinutes = min(max(s.snoozeMinutes, 1), 60)
        s.popupSeconds = min(max(s.popupSeconds, 10), 60)
        s.dailyGoal = min(max(s.dailyGoal, 1), 100)
        s.weekdays = s.weekdays.filter { (1...7).contains($0) }

        let cleaned = s.windows
            .map { TimeWindow(id: $0.id, start: min(max($0.start, 0), 1439), end: min(max($0.end, 0), 1439)) }
            .filter { $0.end >= $0.start }
            .sorted { $0.start < $1.start }
        var merged: [TimeWindow] = []
        for w in cleaned {
            if var last = merged.last, w.start <= last.end {
                last.end = max(last.end, w.end)
                merged[merged.count - 1] = last
            } else {
                merged.append(w)
            }
        }
        s.windows = Array(merged.prefix(Settings.maxWindows))
        s.customMessages = Array(s.customMessages.prefix(Settings.maxCustomMessages))
        return s
    }
}

/// Observable, persisted settings. All mutations go through `update` so they are validated and saved.
final class SettingsStore: ObservableObject {
    static let key = "quench.settings.v1"

    @Published private(set) var settings: Settings
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(Settings.self, from: data) {
            settings = decoded.validated()
        } else {
            settings = Settings().validated()
        }
    }

    func update(_ mutate: (inout Settings) -> Void) {
        var s = settings
        mutate(&s)
        s = s.validated()
        guard s != settings else { return }
        settings = s
        if let data = try? JSONEncoder().encode(s) { defaults.set(data, forKey: Self.key) }
    }

    func reset() {
        update { s in
            let keep = (s.hasOnboarded, s.launchAtLogin)
            s = Settings()
            s.hasOnboarded = keep.0
            s.launchAtLogin = keep.1
        }
    }

    func binding<T>(_ keyPath: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { self.settings[keyPath: keyPath] },
                set: { value in self.update { $0[keyPath: keyPath] = value } })
    }
}
