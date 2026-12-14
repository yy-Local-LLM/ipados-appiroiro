import SwiftUI
import SwiftData

@main
struct TangoApp: App {
    var body: some Scene {
        WindowGroup {
            DeckListView()
        }
        .modelContainer(for: [Deck.self, Card.self])
    }
}

@Model
final class Deck {
    var name: String
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \Card.deck) var cards: [Card] = []

    init(name: String) {
        self.name = name
        self.createdAt = .now
    }

    var dueCards: [Card] { cards.filter { $0.nextReview <= .now } }
    var masteredCount: Int { cards.filter { $0.box >= 5 }.count }
}

@Model
final class Card {
    var front: String
    var back: String
    /// ライトナー方式のボックス番号 (0〜5)
    var box: Int
    var nextReview: Date
    var correctCount: Int
    var wrongCount: Int
    var deck: Deck?

    init(front: String, back: String) {
        self.front = front
        self.back = back
        self.box = 0
        self.nextReview = .now
        self.correctCount = 0
        self.wrongCount = 0
    }

    static let intervals = [0, 1, 2, 4, 8, 16, 32] // 日数

    func answer(correct: Bool) {
        if correct {
            box = min(box + 1, Card.intervals.count - 1)
            correctCount += 1
        } else {
            box = 0
            wrongCount += 1
        }
        let days = Card.intervals[box]
        nextReview = days == 0
            ? Date().addingTimeInterval(60)
            : Calendar.current.date(byAdding: .day, value: days, to: Calendar.current.startOfDay(for: .now))!
    }
}
