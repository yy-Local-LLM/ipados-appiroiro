import SwiftUI
import SwiftData
import Charts

@main
struct WaterLogApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Drink.self)
    }
}

@Model
final class Drink {
    var amount: Int
    var kind: String
    var date: Date

    init(amount: Int, kind: String, date: Date = .now) {
        self.amount = amount
        self.kind = kind
        self.date = date
    }
}

struct DrinkKind: Hashable {
    let name: String
    let emoji: String
    static let all: [DrinkKind] = [
        .init(name: "水", emoji: "💧"),
        .init(name: "お茶", emoji: "🍵"),
        .init(name: "コーヒー", emoji: "☕️"),
        .init(name: "ジュース", emoji: "🧃"),
        .init(name: "牛乳", emoji: "🥛"),
    ]
}

struct Wave: Shape {
    var level: Double
    var phase: Double
    var amplitude: Double = 8

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = Double(rect.width)
        let height = Double(rect.height)
        let baseY = height * (1 - min(max(level, 0), 1))
        path.move(to: CGPoint(x: 0, y: baseY))
        var x = 0.0
        while x <= width {
            let rel = x / width
            let y = baseY + sin(rel * 2 * .pi * 1.5 + phase) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
            x += 2
        }
        path.addLine(to: CGPoint(x: width, y: height))
        path.addLine(to: CGPoint(x: 0, y: height))
        path.closeSubpath()
        return path
    }
}

struct DaySum: Identifiable {
    let day: Date
    let total: Int
    var id: Date { day }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Drink.date, order: .reverse) private var drinks: [Drink]
    @AppStorage("goal") private var goal = 2000
    @State private var kind = DrinkKind.all[0]
    @State private var customAmount = 250.0
    @State private var bump = 0

    private var today: [Drink] { drinks.filter { Calendar.current.isDateInToday($0.date) } }
    private var todayTotal: Int { today.reduce(0) { $0 + $1.amount } }
    private var progress: Double { Double(todayTotal) / Double(max(goal, 1)) }

    private var week: [DaySum] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        return (0..<7).reversed().map { off in
            let day = cal.date(byAdding: .day, value: -off, to: start)!
            let total = drinks.filter { cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.amount }
            return DaySum(day: day, total: total)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    bottle
                    quickButtons
                    weekChart
                    todayList
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color.cyan.opacity(0.06).ignoresSafeArea())
            .navigationTitle("WaterLog")
            .toolbar {
                Menu {
                    Picker("目標", selection: $goal) {
                        ForEach([1200, 1500, 1800, 2000, 2500, 3000], id: \.self) { Text("\($0) ml").tag($0) }
                    }
                } label: {
                    Label("目標", systemImage: "target")
                }
            }
            .sensoryFeedback(.increase, trigger: bump)
        }
    }

    private var bottle: some View {
        ZStack {
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    Wave(level: progress, phase: t * 2, amplitude: 6)
                        .fill(Color.cyan.opacity(0.4))
                    Wave(level: progress, phase: t * 2.6 + 1, amplitude: 9)
                        .fill(Color.blue.opacity(0.5).gradient)
                }
            }
            .animation(.spring(duration: 0.8), value: progress)
            VStack(spacing: 4) {
                Text("\(todayTotal)")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text("/ \(goal) ml")
                    .foregroundStyle(.secondary)
                if progress >= 1 {
                    Text("🎉 目標達成！")
                        .font(.headline)
                        .padding(.top, 4)
                }
            }
        }
        .frame(width: 220, height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 48))
        .overlay(RoundedRectangle(cornerRadius: 48).stroke(Color.blue.opacity(0.4), lineWidth: 4))
    }

    private var quickButtons: some View {
        VStack(spacing: 12) {
            Picker("種類", selection: $kind) {
                ForEach(DrinkKind.all, id: \.self) { Text("\($0.emoji) \($0.name)").tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                ForEach([100, 200, 350, 500], id: \.self) { ml in
                    Button {
                        add(ml)
                    } label: {
                        VStack {
                            Text(kind.emoji).font(.title2)
                            Text("\(ml)ml").font(.caption.bold())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                    .tint(.blue)
                }
            }
            HStack {
                Slider(value: $customAmount, in: 50...1000, step: 10)
                Button("+\(Int(customAmount))ml") { add(Int(customAmount)) }
                    .buttonStyle(.borderedProminent)
                    .monospacedDigit()
            }
        }
    }

    private var weekChart: some View {
        VStack(alignment: .leading) {
            Text("この1週間").font(.headline)
            Chart {
                ForEach(week) { d in
                    BarMark(x: .value("日", d.day, unit: .day), y: .value("ml", d.total))
                        .foregroundStyle(d.total >= goal ? Color.blue.gradient : Color.cyan.gradient)
                        .cornerRadius(5)
                }
                RuleMark(y: .value("目標", goal))
                    .foregroundStyle(.red)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
            .frame(height: 160)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var todayList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("今日の記録").font(.headline)
            if today.isEmpty {
                Text("まだ記録がないよ").foregroundStyle(.secondary)
            }
            ForEach(today) { drink in
                HStack {
                    Text(DrinkKind.all.first { $0.name == drink.kind }?.emoji ?? "💧")
                    Text(drink.kind)
                    Spacer()
                    Text(drink.date.formatted(date: .omitted, time: .shortened)).foregroundStyle(.secondary)
                    Text("\(drink.amount) ml").monospacedDigit().frame(width: 70, alignment: .trailing)
                    Button {
                        withAnimation { context.delete(drink) }
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private func add(_ ml: Int) {
        withAnimation(.spring) {
            context.insert(Drink(amount: ml, kind: kind.name))
        }
        bump += 1
    }
}
