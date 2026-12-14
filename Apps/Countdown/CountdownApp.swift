import SwiftUI
import SwiftData

@main
struct CountdownApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Countdown.self)
    }
}

let cardColors: [Color] = [.pink, .orange, .yellow, .green, .teal, .blue, .indigo, .purple]

@Model
final class Countdown {
    var title: String
    var emoji: String
    var date: Date
    var colorIndex: Int
    var repeatsYearly: Bool

    init(title: String, emoji: String, date: Date, colorIndex: Int, repeatsYearly: Bool) {
        self.title = title
        self.emoji = emoji
        self.date = date
        self.colorIndex = colorIndex
        self.repeatsYearly = repeatsYearly
    }

    var color: Color { cardColors[colorIndex % cardColors.count] }

    /// 毎年繰り返す場合は次回の日付
    var targetDate: Date {
        guard repeatsYearly else { return date }
        let cal = Calendar.current
        let comps = cal.dateComponents([.month, .day, .hour, .minute], from: date)
        let today = cal.startOfDay(for: .now)
        return cal.nextDate(after: today.addingTimeInterval(-1), matching: comps, matchingPolicy: .nextTime) ?? date
    }

    var daysRemaining: Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: targetDate)).day ?? 0
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Countdown.date) private var items: [Countdown]
    @State private var editing: Countdown?
    @State private var showingNew = false

    private var sorted: [Countdown] {
        items.sorted { a, b in
            let da = a.daysRemaining, db = b.daysRemaining
            if (da >= 0) != (db >= 0) { return da >= 0 }
            return da >= 0 ? da < db : da > db
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                    ForEach(sorted) { item in
                        NavigationLink(value: item) {
                            CountdownCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("編集", systemImage: "pencil") { editing = item }
                            Button("削除", systemImage: "trash", role: .destructive) { context.delete(item) }
                        }
                    }
                }
                .padding()
            }
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView("イベントを追加しよう", systemImage: "calendar.badge.clock",
                                           description: Text("誕生日・旅行・試験日などまでの日数を数えるよ"))
                }
            }
            .navigationTitle("あと何日？")
            .navigationDestination(for: Countdown.self) { DetailView(item: $0) }
            .toolbar {
                Button {
                    showingNew = true
                } label: {
                    Label("追加", systemImage: "plus")
                }
            }
            .sheet(isPresented: $showingNew) { EditView(item: nil) }
            .sheet(item: $editing) { EditView(item: $0) }
        }
    }
}

struct CountdownCard: View {
    let item: Countdown

    var body: some View {
        let days = item.daysRemaining
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(item.emoji).font(.largeTitle)
                Text(item.title).font(.headline)
                Text(item.targetDate.formatted(.dateTime.year().month().day().weekday()))
                    .font(.caption)
                    .opacity(0.8)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(days == 0 ? "今日！" : days > 0 ? "あと" : "から")
                    .font(.caption.bold())
                if days != 0 {
                    Text("\(abs(days))")
                        .font(.system(size: 54, weight: .heavy, design: .rounded))
                    Text("日").font(.caption.bold())
                } else {
                    Text("🎉").font(.system(size: 54))
                }
            }
        }
        .foregroundStyle(.white)
        .padding()
        .background(item.color.gradient, in: RoundedRectangle(cornerRadius: 24))
        .opacity(days < 0 ? 0.6 : 1)
    }
}

struct DetailView: View {
    let item: Countdown

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let diff = item.targetDate.timeIntervalSince(ctx.date)
            let total = Int(abs(diff))
            VStack(spacing: 24) {
                Text(item.emoji).font(.system(size: 100))
                Text(item.title).font(.largeTitle.bold())
                Text(diff >= 0 ? "まで" : "から経過").font(.title3)
                HStack(spacing: 16) {
                    unit(total / 86400, "日")
                    unit(total / 3600 % 24, "時間")
                    unit(total / 60 % 60, "分")
                    unit(total % 60, "秒")
                }
                Text("\(total / 604_800)週 \(total / 86400 % 7)日")
                    .foregroundStyle(.white.opacity(0.8))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(item.color.gradient)
        }
        .ignoresSafeArea()
        .toolbarBackground(.hidden, for: .navigationBar)
    }

    private func unit(_ value: Int, _ label: String) -> some View {
        VStack {
            Text("\(value)")
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label).font(.caption)
        }
        .frame(minWidth: 70)
        .padding(.vertical, 12)
        .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct EditView: View {
    let item: Countdown?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var title = ""
    @State private var emoji = "🎂"
    @State private var date = Calendar.current.date(byAdding: .day, value: 30, to: .now)!
    @State private var colorIndex = 0
    @State private var repeatsYearly = false

    private let emojis = ["🎂", "✈️", "🎄", "📝", "💍", "🎓", "🏖️", "🎮", "🎤", "⚽️", "👶", "🌸"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("イベント名", text: $title)
                    DatePicker("日時", selection: $date)
                    Toggle("毎年繰り返す (誕生日・記念日)", isOn: $repeatsYearly)
                }
                Section("アイコン") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(emojis, id: \.self) { e in
                            Text(e).font(.title)
                                .padding(4)
                                .background(e == emoji ? cardColors[colorIndex].opacity(0.3) : .clear, in: Circle())
                                .onTapGesture { emoji = e }
                        }
                    }
                }
                Section("カラー") {
                    HStack {
                        ForEach(cardColors.indices, id: \.self) { i in
                            Circle().fill(cardColors[i]).frame(width: 30)
                                .overlay(Circle().stroke(.primary, lineWidth: i == colorIndex ? 3 : 0))
                                .onTapGesture { colorIndex = i }
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "新しいイベント" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let item {
                            item.title = title
                            item.emoji = emoji
                            item.date = date
                            item.colorIndex = colorIndex
                            item.repeatsYearly = repeatsYearly
                        } else {
                            context.insert(Countdown(title: title, emoji: emoji, date: date, colorIndex: colorIndex, repeatsYearly: repeatsYearly))
                        }
                        dismiss()
                    }
                    .disabled(title.isEmpty)
                }
            }
            .onAppear {
                if let item {
                    title = item.title
                    emoji = item.emoji
                    date = item.date
                    colorIndex = item.colorIndex
                    repeatsYearly = item.repeatsYearly
                }
            }
        }
    }
}
