import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.createdAt) private var habits: [Habit]
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 16)], spacing: 16) {
                    ForEach(habits) { habit in
                        NavigationLink(value: habit) {
                            HabitCard(habit: habit)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("削除", systemImage: "trash", role: .destructive) {
                                withAnimation { context.delete(habit) }
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .overlay {
                if habits.isEmpty {
                    ContentUnavailableView("習慣を追加しよう",
                                           systemImage: "square.grid.3x3.fill",
                                           description: Text("毎日の小さな積み重ねを記録できるよ"))
                }
            }
            .navigationTitle("HabitGrid")
            .navigationDestination(for: Habit.self) { HabitDetail(habit: $0) }
            .toolbar {
                Button {
                    showingAdd = true
                } label: {
                    Label("追加", systemImage: "plus")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddHabitView()
            }
        }
    }
}

struct HabitCard: View {
    @Bindable var habit: Habit

    private var lastSevenDays: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        return (0..<7).reversed().map { cal.date(byAdding: .day, value: -$0, to: today)! }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(habit.emoji)
                    .font(.largeTitle)
                VStack(alignment: .leading) {
                    Text(habit.name)
                        .font(.headline)
                    Text("🔥 \(habit.currentStreak)日連続")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            HStack(spacing: 6) {
                ForEach(lastSevenDays, id: \.self) { day in
                    let done = habit.isDone(on: day)
                    Button {
                        withAnimation(.bouncy) { habit.toggle(day) }
                    } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.weekday(.narrow)))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            ZStack {
                                Circle()
                                    .fill(done ? habit.color : Color(.tertiarySystemFill))
                                if done {
                                    Image(systemName: "checkmark")
                                        .font(.caption.bold())
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: 34, height: 34)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.impact(weight: .light), trigger: done)
                }
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct HabitDetail: View {
    @Bindable var habit: Habit
    private let weeks = 18

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let weekday = cal.component(.weekday, from: today)
        let startOfThisWeek = cal.date(byAdding: .day, value: -(weekday - 1), to: today)!
        let start = cal.date(byAdding: .day, value: -7 * (weeks - 1), to: startOfThisWeek)!

        return List {
            Section {
                HStack {
                    StatBox(title: "現在の連続", value: "\(habit.currentStreak)日", color: habit.color)
                    StatBox(title: "最長記録", value: "\(habit.bestStreak)日", color: habit.color)
                    StatBox(title: "30日達成率", value: "\(Int(habit.monthlyRate * 100))%", color: habit.color)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section("過去\(weeks)週間") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(0..<weeks, id: \.self) { w in
                            VStack(spacing: 4) {
                                ForEach(0..<7, id: \.self) { d in
                                    let date = cal.date(byAdding: .day, value: w * 7 + d, to: start)!
                                    let future = date > today
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(future ? Color.clear : (habit.isDone(on: date) ? habit.color : Color(.tertiarySystemFill)))
                                        .frame(width: 16, height: 16)
                                        .onTapGesture {
                                            guard !future else { return }
                                            withAnimation { habit.toggle(date) }
                                        }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
                .defaultScrollAnchor(.trailing)
            }
            Section("設定") {
                TextField("名前", text: $habit.name)
                TextField("絵文字", text: $habit.emoji)
                Picker("カラー", selection: $habit.colorIndex) {
                    ForEach(habitPalette.indices, id: \.self) { i in
                        Label("カラー \(i + 1)", systemImage: "circle.fill")
                            .foregroundStyle(habitPalette[i])
                            .tag(i)
                    }
                }
            }
        }
        .navigationTitle("\(habit.emoji) \(habit.name)")
    }
}

struct StatBox: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct AddHabitView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var emoji = "💪"
    @State private var colorIndex = 0

    private let suggestions = ["💪", "📚", "🏃", "🧘", "💧", "🥗", "😴", "✍️", "🎸", "🧹", "💊", "🌱"]

    var body: some View {
        NavigationStack {
            Form {
                Section("名前") {
                    TextField("例: 読書30分", text: $name)
                }
                Section("アイコン") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(suggestions, id: \.self) { e in
                            Text(e)
                                .font(.title)
                                .padding(6)
                                .background(emoji == e ? habitPalette[colorIndex].opacity(0.3) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { emoji = e }
                        }
                    }
                    TextField("自由入力", text: $emoji)
                }
                Section("カラー") {
                    HStack {
                        ForEach(habitPalette.indices, id: \.self) { i in
                            Circle()
                                .fill(habitPalette[i])
                                .frame(width: 30, height: 30)
                                .overlay {
                                    if i == colorIndex {
                                        Image(systemName: "checkmark").foregroundStyle(.white).font(.caption.bold())
                                    }
                                }
                                .onTapGesture { colorIndex = i }
                        }
                    }
                }
            }
            .navigationTitle("新しい習慣")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") {
                        context.insert(Habit(name: name, emoji: emoji.isEmpty ? "⭐️" : String(emoji.prefix(2)), colorIndex: colorIndex))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
