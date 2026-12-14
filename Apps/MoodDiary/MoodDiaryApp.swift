import SwiftUI
import SwiftData
import Charts

@main
struct MoodDiaryApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: DiaryEntry.self)
    }
}

enum Mood: Int, CaseIterable, Identifiable {
    case awful = 1, bad, okay, good, great
    var id: Int { rawValue }
    var emoji: String {
        switch self {
        case .awful: "😫"
        case .bad: "😔"
        case .okay: "😐"
        case .good: "🙂"
        case .great: "😆"
        }
    }
    var label: String {
        switch self {
        case .awful: "最悪"
        case .bad: "いまいち"
        case .okay: "ふつう"
        case .good: "いい感じ"
        case .great: "最高"
        }
    }
    var color: Color {
        switch self {
        case .awful: .purple
        case .bad: .blue
        case .okay: .gray
        case .good: .green
        case .great: .orange
        }
    }
}

@Model
final class DiaryEntry {
    @Attribute(.unique) var day: Date
    var moodRaw: Int
    var text: String
    var tags: [String]
    var gratitude: String

    init(day: Date, mood: Mood = .okay) {
        self.day = Calendar.current.startOfDay(for: day)
        self.moodRaw = mood.rawValue
        self.text = ""
        self.tags = []
        self.gratitude = ""
    }

    var mood: Mood {
        get { Mood(rawValue: moodRaw) ?? .okay }
        set { moodRaw = newValue.rawValue }
    }
}

let allTags = ["仕事", "勉強", "運動", "家族", "友達", "恋愛", "趣味", "睡眠", "食事", "天気", "旅行", "健康"]

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DiaryEntry.day, order: .reverse) private var entries: [DiaryEntry]
    @State private var month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: .now))!
    @State private var selectedDay: IdentifiableDate?

    struct IdentifiableDate: Identifiable {
        let date: Date
        var id: Date { date }
    }

    private var byDay: [Date: DiaryEntry] {
        Dictionary(entries.map { ($0.day, $0) }, uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    calendar
                    monthStats
                    recentList
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("きもち日記")
            .toolbar {
                Button {
                    selectedDay = IdentifiableDate(date: Calendar.current.startOfDay(for: .now))
                } label: {
                    Label("今日を書く", systemImage: "square.and.pencil")
                }
            }
            .sheet(item: $selectedDay) { d in
                EntryEditor(day: d.date, existing: byDay[d.date])
            }
        }
    }

    private var calendar: some View {
        let cal = Calendar.current
        let range = cal.range(of: .day, in: .month, for: month)!
        let firstWeekday = cal.component(.weekday, from: month) - 1
        let days: [Date?] = Array(repeating: nil, count: firstWeekday)
            + range.map { cal.date(byAdding: .day, value: $0 - 1, to: month)! }
        return VStack(spacing: 12) {
            HStack {
                Button { month = cal.date(byAdding: .month, value: -1, to: month)! } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.year().month(.wide))).font(.headline)
                Spacer()
                Button { month = cal.date(byAdding: .month, value: 1, to: month)! } label: { Image(systemName: "chevron.right") }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                ForEach(["日", "月", "火", "水", "木", "金", "土"], id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let entry = byDay[day]
                        let future = day > Date()
                        Button {
                            selectedDay = IdentifiableDate(date: day)
                        } label: {
                            VStack(spacing: 2) {
                                Text("\(cal.component(.day, from: day))")
                                    .font(.caption2)
                                    .foregroundStyle(cal.isDateInToday(day) ? Color.red : Color.secondary)
                                Text(entry?.mood.emoji ?? "・")
                                    .font(entry == nil ? .caption : .title2)
                                    .frame(height: 30)
                            }
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(entry.map { $0.mood.color.opacity(0.15) } ?? Color.clear, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(future)
                        .opacity(future ? 0.3 : 1)
                    } else {
                        Color.clear.frame(height: 50)
                    }
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var monthStats: some View {
        let monthly = entries.filter { Calendar.current.isDate($0.day, equalTo: month, toGranularity: .month) }
        let avg = monthly.isEmpty ? 0 : Double(monthly.map(\.moodRaw).reduce(0, +)) / Double(monthly.count)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("今月のきもち").font(.headline)
                Spacer()
                Text("記録 \(monthly.count)日 ・ 平均 \(avg, specifier: "%.1f")")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if monthly.count >= 2 {
                Chart(monthly.sorted { $0.day < $1.day }) { e in
                    LineMark(x: .value("日", e.day, unit: .day), y: .value("気分", e.moodRaw))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Color.orange.gradient)
                    PointMark(x: .value("日", e.day, unit: .day), y: .value("気分", e.moodRaw))
                        .foregroundStyle(e.mood.color)
                }
                .chartYScale(domain: 1...5)
                .chartYAxis {
                    AxisMarks(values: [1, 2, 3, 4, 5]) { v in
                        AxisValueLabel { Text(Mood(rawValue: v.as(Int.self) ?? 3)?.emoji ?? "") }
                        AxisGridLine()
                    }
                }
                .frame(height: 160)
            }
            HStack {
                ForEach(Mood.allCases.reversed()) { m in
                    let n = monthly.filter { $0.mood == m }.count
                    VStack {
                        Text(m.emoji).font(.title2)
                        Text("\(n)").font(.caption.bold())
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var recentList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("最近の日記").font(.headline)
            ForEach(entries.prefix(10)) { e in
                Button {
                    selectedDay = IdentifiableDate(date: e.day)
                } label: {
                    HStack(alignment: .top) {
                        Text(e.mood.emoji).font(.largeTitle)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(e.day.formatted(.dateTime.month().day().weekday())).font(.subheadline.bold())
                            if !e.text.isEmpty { Text(e.text).lineLimit(2).font(.subheadline) }
                            if !e.tags.isEmpty {
                                Text(e.tags.map { "#\($0)" }.joined(separator: " ")).font(.caption).foregroundStyle(.tint)
                            }
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct EntryEditor: View {
    let day: Date
    let existing: DiaryEntry?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var mood: Mood = .okay
    @State private var text = ""
    @State private var gratitude = ""
    @State private var tags: Set<String> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("今日のきもち") {
                    HStack {
                        ForEach(Mood.allCases) { m in
                            VStack {
                                Text(m.emoji).font(.system(size: 40))
                                    .scaleEffect(mood == m ? 1.2 : 0.9)
                                    .opacity(mood == m ? 1 : 0.4)
                                Text(m.label).font(.caption2)
                            }
                            .frame(maxWidth: .infinity)
                            .onTapGesture { withAnimation(.bouncy) { mood = m } }
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section("タグ") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 8) {
                        ForEach(allTags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(tags.contains(tag) ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
                                .foregroundStyle(tags.contains(tag) ? Color.white : Color.primary)
                                .onTapGesture {
                                    if tags.contains(tag) { tags.remove(tag) } else { tags.insert(tag) }
                                }
                        }
                    }
                }
                Section("できごと") {
                    TextField("今日はどんな日だった？", text: $text, axis: .vertical).lineLimit(5...15)
                }
                Section("感謝していること") {
                    TextField("小さなことでもOK", text: $gratitude, axis: .vertical).lineLimit(2...5)
                }
                if existing != nil {
                    Section {
                        Button("この日の日記を削除", role: .destructive) {
                            if let existing { context.delete(existing) }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(day.formatted(.dateTime.month().day().weekday()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save() } }
            }
            .onAppear {
                if let existing {
                    mood = existing.mood
                    text = existing.text
                    gratitude = existing.gratitude
                    tags = Set(existing.tags)
                }
            }
        }
    }

    private func save() {
        let entry = existing ?? {
            let e = DiaryEntry(day: day)
            context.insert(e)
            return e
        }()
        entry.mood = mood
        entry.text = text
        entry.gratitude = gratitude
        entry.tags = allTags.filter { tags.contains($0) }
        dismiss()
    }
}
