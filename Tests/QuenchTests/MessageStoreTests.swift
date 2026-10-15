import XCTest
@testable import Quench

final class MessageStoreTests: XCTestCase {
    private func msg(_ n: Int) -> Message { Message(emoji: "💧", title: "T\(n)", body: "B\(n)") }
    private func suite() -> UserDefaults {
        let name = "quench.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testNoRepeatUntilPoolExhausted() {
        let pool = (0..<10).map(msg)
        var bag: [String] = []; var last: String? = nil
        var seen = Set<String>()
        for _ in 0..<10 {
            seen.insert(MessageStore.pick(pool: pool, bag: &bag, last: &last, shuffler: { $0.shuffled() }).key)
        }
        XCTAssertEqual(seen.count, 10)
    }

    func testFirstOfNewBagNeverEqualsLastOfPrevious() {
        let pool = (0..<3).map(msg)
        var bag: [String] = []; var last: String? = nil
        var flip = false
        // Alternates ascending / descending so a naive implementation would repeat the last message.
        let shuffler: ([Message]) -> [Message] = { m in
            defer { flip.toggle() }
            let sorted = m.sorted { $0.key < $1.key }
            return flip ? sorted.reversed() : sorted
        }
        var previous: String? = nil
        for _ in 0..<60 {
            let k = MessageStore.pick(pool: pool, bag: &bag, last: &last, shuffler: shuffler).key
            XCTAssertNotEqual(k, previous)
            previous = k
        }
    }

    func testRemovedMessagesLeaveTheBag() {
        var bag = ["💧|T0|B0", "💧|T1|B1", "💧|GONE|x"]
        var last: String? = nil
        let m = MessageStore.pick(pool: [msg(0), msg(1)], bag: &bag, last: &last, shuffler: { $0 })
        XCTAssertEqual(m.title, "T0")
        XCTAssertEqual(bag, ["💧|T1|B1"])
    }

    func testPoolMixesBuiltInAndCustomAndSkipsBlankTitles() {
        let store = MessageStore(builtIn: [msg(1), msg(2)], defaults: suite())
        var s = Settings()
        s.customMessages = [CustomMessage(emoji: "🍵", title: "Tea time", body: "Or water"),
                            CustomMessage(emoji: "", title: "  ", body: "ignored")]
        XCTAssertEqual(store.pool(for: s).count, 3)
        s.useBuiltInMessages = false
        XCTAssertEqual(store.pool(for: s).map(\.title), ["Tea time"])
    }

    func testEmptyPoolFallsBack() {
        let store = MessageStore(builtIn: [msg(1)], defaults: suite())
        var s = Settings(); s.useBuiltInMessages = false
        XCTAssertEqual(store.next(settings: s), Message.fallback)
    }

    func testBagSurvivesRelaunch() {
        let d = suite()
        let pool = (0..<5).map(msg)
        let first = MessageStore(builtIn: pool, defaults: d)
        var seen = [first.next(settings: Settings()).key, first.next(settings: Settings()).key]
        let second = MessageStore(builtIn: pool, defaults: d)   // simulates app restart
        for _ in 0..<3 { seen.append(second.next(settings: Settings()).key) }
        XCTAssertEqual(Set(seen).count, 5)
    }

    func testBundledMessagesLoadAndAreWellFormed() {
        let all = MessageStore.loadBuiltIn()
        XCTAssertGreaterThan(all.count, 100)
        XCTAssertTrue(all.allSatisfy { !$0.title.isEmpty && !$0.emoji.isEmpty })
        XCTAssertEqual(Set(all.map(\.key)).count, all.count, "duplicate messages")
        XCTAssertTrue(all.allSatisfy { $0.title.count <= 32 && $0.body.count <= 80 }, "message too long for popup layout")
    }
}
