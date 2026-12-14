import SwiftUI
import SwiftData

@main
struct HabitGridApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Habit.self)
    }
}

let habitPalette: [Color] = [.green, .blue, .orange, .pink, .purple, .teal, .red, .indigo]

@Model
final class Habit {
    var name: String
    var emoji: String
    var colorIndex: Int
    var createdAt: Date
    var completions: [Date]

    init(name: String, emoji: String, colorIndex: Int) {
        self.name = name
        self.emoji = emoji
        self.colorIndex = colorIndex
        self.createdAt = .now
        self.completions = []
    }

    var color: Color { habitPalette[colorIndex % habitPalette.count] }

    func isDone(on day: Date) -> Bool {
        completions.contains(Calendar.current.startOfDay(for: day))
    }

    func toggle(_ day: Date) {
        let d = Calendar.current.startOfDay(for: day)
        if let i = completions.firstIndex(of: d) {
            completions.remove(at: i)
        } else {
            completions.append(d)
        }
    }

    var currentStreak: Int {
        let cal = Calendar.current
        let set = Set(completions)
        var day = cal.startOfDay(for: .now)
        if !set.contains(day) {
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while set.contains(day) {
            count += 1
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    var bestStreak: Int {
        let cal = Calendar.current
        var best = 0
        var current = 0
        var previous: Date?
        for d in Set(completions).sorted() {
            if let p = previous, cal.date(byAdding: .day, value: 1, to: p) == d {
                current += 1
            } else {
                current = 1
            }
            best = max(best, current)
            previous = d
        }
        return best
    }

    /// 直近30日の達成率
    var monthlyRate: Double {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let set = Set(completions)
        let hits = (0..<30).filter { offset in
            set.contains(cal.date(byAdding: .day, value: -offset, to: today)!)
        }.count
        return Double(hits) / 30
    }
}
