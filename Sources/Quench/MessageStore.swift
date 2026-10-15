import Foundation

struct Message: Codable, Equatable {
    var emoji: String
    var title: String
    var body: String
    var key: String { "\(emoji)|\(title)|\(body)" }

    static let fallback = Message(emoji: "💧", title: "Sip o'clock!", body: "Take a small sip of water.")
}

/// Picks messages from a shuffle bag: nothing repeats until every message has been shown,
/// and the first message of a fresh bag never equals the last one of the previous bag.
final class MessageStore {
    private static let bagKey = "quench.messages.bag"
    private static let lastKey = "quench.messages.last"

    private let builtIn: [Message]
    private let defaults: UserDefaults
    private let shuffler: ([Message]) -> [Message]

    init(builtIn: [Message] = MessageStore.loadBuiltIn(),
         defaults: UserDefaults = .standard,
         shuffler: @escaping ([Message]) -> [Message] = { $0.shuffled() }) {
        self.builtIn = builtIn
        self.defaults = defaults
        self.shuffler = shuffler
    }

    static func loadBuiltIn() -> [Message] {
        var urls: [URL] = []
        if let u = Bundle.main.url(forResource: "messages", withExtension: "json") { urls.append(u) }
        // `swift run` fallback: resource sits next to the sources.
        urls.append(URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Resources/messages.json"))
        for url in urls {
            if let data = try? Data(contentsOf: url),
               let msgs = try? JSONDecoder().decode([Message].self, from: data), !msgs.isEmpty {
                return msgs
            }
        }
        return [Message.fallback]
    }

    func pool(for settings: Settings) -> [Message] {
        var p: [Message] = settings.useBuiltInMessages ? builtIn : []
        p += settings.customMessages
            .filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { Message(emoji: $0.emoji.isEmpty ? "💧" : $0.emoji, title: $0.title, body: $0.body) }
        return p
    }

    func next(settings: Settings) -> Message {
        let pool = pool(for: settings)
        guard !pool.isEmpty else { return .fallback }
        var bag = defaults.stringArray(forKey: Self.bagKey) ?? []
        var last = defaults.string(forKey: Self.lastKey)
        let message = Self.pick(pool: pool, bag: &bag, last: &last, shuffler: shuffler)
        defaults.set(bag, forKey: Self.bagKey)
        defaults.set(last, forKey: Self.lastKey)
        return message
    }

    /// Pure core of the shuffle bag (exposed for tests).
    static func pick(pool: [Message], bag: inout [String], last: inout String?,
                     shuffler: ([Message]) -> [Message]) -> Message {
        let byKey = Dictionary(pool.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        bag = bag.filter { byKey[$0] != nil }
        if bag.isEmpty {
            var keys = shuffler(Array(byKey.values)).map(\.key)
            if keys.count > 1, keys.first == last { keys.swapAt(0, keys.count - 1) }
            bag = keys
        }
        let key = bag.removeFirst()
        last = key
        return byKey[key] ?? .fallback
    }
}
