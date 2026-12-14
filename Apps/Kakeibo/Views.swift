import SwiftUI
import SwiftData
import Charts

struct RootView: View {
    @State private var month = Date().startOfMonth
    @State private var showingAdd = false

    var body: some View {
        TabView {
            NavigationStack {
                HistoryView(month: $month)
                    .toolbar { addButton }
            }
            .tabItem { Label("履歴", systemImage: "list.bullet.rectangle") }

            NavigationStack {
                ReportView(month: $month)
                    .toolbar { addButton }
            }
            .tabItem { Label("レポート", systemImage: "chart.pie.fill") }
        }
        .sheet(isPresented: $showingAdd) {
            AddEntryView()
        }
    }

    private var addButton: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                showingAdd = true
            } label: {
                Label("記録", systemImage: "plus.circle.fill")
            }
        }
    }
}

struct MonthSwitcher: View {
    @Binding var month: Date

    var body: some View {
        HStack {
            Button { month = month.addingMonths(-1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(month.formatted(.dateTime.year().month(.wide)))
                .font(.headline)
            Spacer()
            Button { month = month.addingMonths(1) } label: { Image(systemName: "chevron.right") }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 4)
    }
}

struct HistoryView: View {
    @Binding var month: Date
    @Environment(\.modelContext) private var context
    @Query(sort: \Entry.date, order: .reverse) private var entries: [Entry]

    private var monthly: [Entry] { entries.filter { $0.date.isSameMonth(as: month) } }
    private var income: Int { monthly.filter(\.isIncome).reduce(0) { $0 + $1.amount } }
    private var expense: Int { monthly.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount } }

    private var grouped: [DayGroup] {
        let dict = Dictionary(grouping: monthly) { Calendar.current.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { DayGroup(day: $0, items: dict[$0]!) }
    }

    var body: some View {
        List {
            Section {
                MonthSwitcher(month: $month)
                HStack {
                    SummaryCell(title: "収入", value: income, color: .green)
                    SummaryCell(title: "支出", value: expense, color: .red)
                    SummaryCell(title: "収支", value: income - expense, color: income >= expense ? .blue : .orange)
                }
            }
            ForEach(grouped) { group in
                Section {
                    ForEach(group.items) { entry in
                        EntryRow(entry: entry)
                    }
                    .onDelete { offsets in
                        for i in offsets { context.delete(group.items[i]) }
                    }
                } header: {
                    HStack {
                        Text(group.day.formatted(.dateTime.month().day().weekday()))
                        Spacer()
                        let dayTotal = group.items.reduce(0) { $0 + ($1.isIncome ? $1.amount : -$1.amount) }
                        Text(dayTotal.yen)
                            .foregroundStyle(dayTotal >= 0 ? Color.green : Color.secondary)
                    }
                }
            }
        }
        .overlay {
            if monthly.isEmpty {
                ContentUnavailableView("この月の記録はありません", systemImage: "yensign.circle",
                                       description: Text("＋ボタンから記録しよう"))
            }
        }
        .navigationTitle("家計簿")
    }
}

struct DayGroup: Identifiable {
    let day: Date
    let items: [Entry]
    var id: Date { day }
}

struct SummaryCell: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.yen)
                .font(.subheadline.bold())
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

struct EntryRow: View {
    let entry: Entry

    var body: some View {
        let cat = Category.find(entry.category)
        HStack(spacing: 12) {
            Image(systemName: cat.icon)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(cat.color.gradient, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading) {
                Text(entry.category)
                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text((entry.isIncome ? "+" : "-") + entry.amount.yen)
                .monospacedDigit()
                .foregroundStyle(entry.isIncome ? Color.green : Color.primary)
        }
    }
}

struct CategoryTotal: Identifiable {
    let name: String
    let total: Int
    var id: String { name }
}

struct DailyTotal: Identifiable {
    let day: Date
    let total: Int
    var id: Date { day }
}

struct ReportView: View {
    @Binding var month: Date
    @Query(sort: \Entry.date) private var entries: [Entry]

    private var expenses: [Entry] { entries.filter { !$0.isIncome && $0.date.isSameMonth(as: month) } }

    private var byCategory: [CategoryTotal] {
        Dictionary(grouping: expenses, by: \.category)
            .map { CategoryTotal(name: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.total > $1.total }
    }

    private var daily: [DailyTotal] {
        Dictionary(grouping: expenses) { Calendar.current.startOfDay(for: $0.date) }
            .map { DailyTotal(day: $0.key, total: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.day < $1.day }
    }

    private var total: Int { expenses.reduce(0) { $0 + $1.amount } }

    var body: some View {
        List {
            Section { MonthSwitcher(month: $month) }

            if expenses.isEmpty {
                ContentUnavailableView("データがありません", systemImage: "chart.pie")
            } else {
                Section("カテゴリ別支出") {
                    Chart(byCategory) { item in
                        SectorMark(angle: .value("金額", item.total),
                                   innerRadius: .ratio(0.6),
                                   angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(Category.find(item.name).color)
                    }
                    .chartBackground { _ in
                        VStack {
                            Text("合計").font(.caption).foregroundStyle(.secondary)
                            Text(total.yen).font(.title3.bold())
                        }
                    }
                    .frame(height: 240)
                    .padding(.vertical)

                    ForEach(byCategory) { item in
                        let cat = Category.find(item.name)
                        HStack {
                            Image(systemName: cat.icon).foregroundStyle(cat.color).frame(width: 24)
                            Text(item.name)
                            Spacer()
                            Text(item.total.yen).monospacedDigit()
                            Text(String(format: "%.0f%%", Double(item.total) / Double(max(total, 1)) * 100))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                }

                Section("日別支出") {
                    Chart(daily) { item in
                        BarMark(x: .value("日", item.day, unit: .day),
                                y: .value("金額", item.total))
                            .foregroundStyle(Color.orange.gradient)
                    }
                    .frame(height: 200)
                    .padding(.vertical)
                    LabeledContent("1日平均", value: (total / max(daily.count, 1)).yen)
                }
            }
        }
        .navigationTitle("レポート")
    }
}

struct AddEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var isIncome = false
    @State private var amountText = ""
    @State private var category = Category.expenses[0].name
    @State private var note = ""
    @State private var date = Date()
    @FocusState private var amountFocused: Bool

    private var categories: [Category] { isIncome ? Category.incomes : Category.expenses }

    var body: some View {
        NavigationStack {
            Form {
                Picker("種類", selection: $isIncome) {
                    Text("支出").tag(false)
                    Text("収入").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: isIncome) { _, _ in category = categories[0].name }

                Section("金額") {
                    HStack {
                        Text("¥").font(.title.bold())
                        TextField("0", text: $amountText)
                            .keyboardType(.numberPad)
                            .font(.largeTitle.bold())
                            .focused($amountFocused)
                    }
                }

                Section("カテゴリ") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(categories, id: \.self) { cat in
                            VStack(spacing: 4) {
                                Image(systemName: cat.icon)
                                    .font(.title3)
                                    .foregroundStyle(category == cat.name ? .white : cat.color)
                                    .frame(width: 48, height: 48)
                                    .background(category == cat.name ? cat.color : cat.color.opacity(0.15),
                                                in: RoundedRectangle(cornerRadius: 12))
                                Text(cat.name).font(.caption2)
                            }
                            .onTapGesture { category = cat.name }
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    DatePicker("日付", selection: $date, displayedComponents: .date)
                    TextField("メモ", text: $note)
                }
            }
            .navigationTitle("記録する")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard let amount = Int(amountText), amount > 0 else { return }
                        context.insert(Entry(amount: amount, category: category, note: note, date: date, isIncome: isIncome))
                        dismiss()
                    }
                    .disabled((Int(amountText) ?? 0) <= 0)
                }
            }
            .onAppear { amountFocused = true }
        }
    }
}
