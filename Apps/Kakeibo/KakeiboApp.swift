import SwiftUI
import SwiftData

@main
struct KakeiboApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: Entry.self)
    }
}

@Model
final class Entry {
    var amount: Int
    var category: String
    var note: String
    var date: Date
    var isIncome: Bool

    init(amount: Int, category: String, note: String, date: Date, isIncome: Bool) {
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
        self.isIncome = isIncome
    }
}

struct Category: Hashable {
    let name: String
    let icon: String
    let color: Color

    static let expenses: [Category] = [
        .init(name: "食費", icon: "fork.knife", color: .orange),
        .init(name: "日用品", icon: "basket.fill", color: .mint),
        .init(name: "交通", icon: "tram.fill", color: .blue),
        .init(name: "住居", icon: "house.fill", color: .brown),
        .init(name: "光熱費", icon: "bolt.fill", color: .yellow),
        .init(name: "通信", icon: "wifi", color: .cyan),
        .init(name: "趣味", icon: "gamecontroller.fill", color: .purple),
        .init(name: "交際", icon: "person.2.fill", color: .pink),
        .init(name: "衣服", icon: "tshirt.fill", color: .indigo),
        .init(name: "医療", icon: "cross.case.fill", color: .red),
        .init(name: "教育", icon: "book.fill", color: .teal),
        .init(name: "その他", icon: "ellipsis.circle.fill", color: .gray),
    ]

    static let incomes: [Category] = [
        .init(name: "給料", icon: "yensign.circle.fill", color: .green),
        .init(name: "賞与", icon: "gift.fill", color: .mint),
        .init(name: "副業", icon: "briefcase.fill", color: .teal),
        .init(name: "臨時収入", icon: "sparkles", color: .yellow),
        .init(name: "その他収入", icon: "plus.circle.fill", color: .gray),
    ]

    static func find(_ name: String) -> Category {
        (expenses + incomes).first { $0.name == name } ?? .init(name: name, icon: "questionmark.circle", color: .gray)
    }
}

extension Int {
    var yen: String { formatted(.currency(code: "JPY")) }
}

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self))!
    }

    func addingMonths(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: n, to: self)!
    }

    func isSameMonth(as other: Date) -> Bool {
        Calendar.current.isDate(self, equalTo: other, toGranularity: .month)
    }
}
