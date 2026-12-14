import SwiftUI

@main
struct TallyCounterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct Counter: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var value: Int = 0
    var step: Int = 1
    var colorIndex: Int
    var goal: Int?
    var log: [Date] = []
}

let counterColors: [Color] = [.blue, .green, .orange, .pink, .purple, .teal, .red, .indigo]

@Observable
final class CounterStore {
    var counters: [Counter]

    init() {
        if let data = UserDefaults.standard.data(forKey: "counters"),
           let list = try? JSONDecoder().decode([Counter].self, from: data) {
            counters = list
        } else {
            counters = [Counter(name: "カウンター", colorIndex: 0)]
        }
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(counters), forKey: "counters")
    }

    func increment(_ id: UUID, by sign: Int) {
        guard let i = counters.firstIndex(where: { $0.id == id }) else { return }
        counters[i].value += counters[i].step * sign
        if sign > 0 { counters[i].log.append(.now) }
    }
}

struct ContentView: View {
    @State private var store = CounterStore()
    @State private var selected: UUID?
    @State private var editing: Counter?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                    ForEach(store.counters) { counter in
                        CounterTile(counter: counter,
                                    onPlus: { store.increment(counter.id, by: 1) },
                                    onMinus: { store.increment(counter.id, by: -1) })
                            .contextMenu {
                                Button("編集", systemImage: "pencil") { editing = counter }
                                Button("リセット", systemImage: "arrow.counterclockwise") {
                                    if let i = store.counters.firstIndex(of: counter) {
                                        store.counters[i].value = 0
                                        store.counters[i].log = []
                                    }
                                }
                                Button("削除", systemImage: "trash", role: .destructive) {
                                    store.counters.removeAll { $0.id == counter.id }
                                }
                            }
                    }
                }
                .padding()
            }
            .navigationTitle("カウンター")
            .onChange(of: store.counters) { _, _ in store.save() }
            .toolbar {
                Button {
                    let c = Counter(name: "カウンター\(store.counters.count + 1)", colorIndex: store.counters.count % counterColors.count)
                    withAnimation { store.counters.append(c) }
                } label: {
                    Label("追加", systemImage: "plus")
                }
            }
            .sheet(item: $editing) { c in
                CounterEditor(counter: c) { updated in
                    if let i = store.counters.firstIndex(where: { $0.id == updated.id }) {
                        store.counters[i] = updated
                    }
                }
            }
        }
    }
}

struct CounterTile: View {
    let counter: Counter
    let onPlus: () -> Void
    let onMinus: () -> Void

    private var color: Color { counterColors[counter.colorIndex % counterColors.count] }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(counter.name).font(.headline)
                Spacer()
                if let goal = counter.goal {
                    Text("目標 \(goal)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text("\(counter.value)")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(counter.value)))
                .foregroundStyle(color)
                .frame(maxWidth: .infinity)
                .frame(height: 110)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.snappy) { onPlus() } }
            if let goal = counter.goal, goal > 0 {
                ProgressView(value: min(Double(counter.value), Double(goal)), total: Double(goal))
                    .tint(color)
            }
            HStack(spacing: 12) {
                Button {
                    withAnimation(.snappy) { onMinus() }
                } label: {
                    Image(systemName: "minus").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.bordered)
                Button {
                    withAnimation(.snappy) { onPlus() }
                } label: {
                    Image(systemName: "plus").font(.title2.bold()).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
            }
            .tint(color)
            if let last = counter.log.last {
                Text("最後: \(last.formatted(date: .omitted, time: .standard)) ・ 今日 \(counter.log.filter { Calendar.current.isDateInToday($0) }.count)回")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 24))
        .sensoryFeedback(.increase, trigger: counter.value)
    }
}

struct CounterEditor: View {
    @State var counter: Counter
    let onSave: (Counter) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var hasGoal = false
    @State private var goal = 10

    var body: some View {
        NavigationStack {
            Form {
                TextField("名前", text: $counter.name)
                Stepper("ステップ: \(counter.step)", value: $counter.step, in: 1...100)
                Stepper("現在値: \(counter.value)", value: $counter.value)
                Toggle("目標を設定", isOn: $hasGoal)
                if hasGoal {
                    Stepper("目標: \(goal)", value: $goal, in: 1...100_000)
                }
                Picker("カラー", selection: $counter.colorIndex) {
                    ForEach(counterColors.indices, id: \.self) { i in
                        Image(systemName: "circle.fill").foregroundStyle(counterColors[i]).tag(i)
                    }
                }
                .pickerStyle(.palette)
            }
            .navigationTitle("編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        counter.goal = hasGoal ? goal : nil
                        onSave(counter)
                        dismiss()
                    }
                }
            }
            .onAppear {
                hasGoal = counter.goal != nil
                goal = counter.goal ?? 10
            }
        }
    }
}
