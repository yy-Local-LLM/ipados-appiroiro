import SwiftUI
import SwiftData
import Charts
import UserNotifications

@main
struct SubsTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) }
        }
        .modelContainer(for: SubItem.self)
    }
}

enum Cycle: String, CaseIterable, Identifiable {
    case weekly = "毎週", monthly = "毎月", yearly = "毎年"
    var id: String { rawValue }
    var monthlyFactor: Double {
        switch self {
        case .weekly: 52.0 / 12
        case .monthly: 1
        case .yearly: 1.0 / 12
        }
    }
    var component: Calendar.Component {
        switch self {
        case .weekly: .weekOfYear
        case .monthly: .month
        case .yearly: .year
        }
    }
}

let subCategories = ["動画", "音楽", "クラウド", "ゲーム", "ニュース", "学習", "仕事", "フィットネス", "その他"]
let subColors: [Color] = [.red, .green, .blue, .purple, .orange, .teal, .indigo, .pink, .gray]

@Model
final class SubItem {
    var uid: UUID
    var name: String
    var price: Int
    var cycleRaw: String
    var startDate: Date
    var category: String
    var colorIndex: Int
    var remind: Bool
    var memo: String
    var isPaused: Bool

    init(name: String, price: Int, cycle: Cycle, startDate: Date, category: String, colorIndex: Int) {
        self.uid = UUID()
        self.name = name
        self.price = price
        self.cycleRaw = cycle.rawValue
        self.startDate = startDate
        self.category = category
        self.colorIndex = colorIndex
        self.remind = true
        self.memo = ""
        self.isPaused = false
    }

    var cycle: Cycle { Cycle(rawValue: cycleRaw) ?? .monthly }
    var monthlyCost: Double { isPaused ? 0 : Double(price) * cycle.monthlyFactor }
    var color: Color { subColors[colorIndex % subColors.count] }

    /// 次回の請求日
    var nextBilling: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        var date = cal.startOfDay(for: startDate)
        var n = 0
        while date < today && n < 2000 {
            n += 1
            date = cal.date(byAdding: cycle.component, value: n, to: cal.startOfDay(for: startDate)) ?? today
        }
        return date
    }

    var daysUntilBilling: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: nextBilling).day ?? 0
    }
}

enum Notifier {
    static func schedule(_ sub: SubItem) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [sub.uid.uuidString])
        guard sub.remind, !sub.isPaused,
              let fire = Calendar.current.date(byAdding: .day, value: -1, to: sub.nextBilling) else { return }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: fire)
        comps.hour = 9
        let content = UNMutableNotificationContent()
        content.title = "明日は「\(sub.name)」の請求日"
        content.body = "\(sub.price.formatted(.currency(code: "JPY"))) が請求されます。使っていなければ解約を検討しよう"
        content.sound = .default
        center.add(UNNotificationRequest(identifier: sub.uid.uuidString, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
    }
}

struct CategoryCost: Identifiable {
    let name: String
    let cost: Double
    var id: String { name }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SubItem.name) private var subs: [SubItem]
    @State private var editing: SubItem?
    @State private var showingNew = false

    private var monthlyTotal: Double { subs.reduce(0) { $0 + $1.monthlyCost } }
    private var upcoming: [SubItem] { subs.filter { !$0.isPaused }.sorted { $0.nextBilling < $1.nextBilling } }
    private var byCategory: [CategoryCost] {
        Dictionary(grouping: subs, by: \.category)
            .map { CategoryCost(name: $0.key, cost: $0.value.reduce(0) { $0 + $1.monthlyCost }) }
            .filter { $0.cost > 0 }
            .sorted { $0.cost > $1.cost }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("月額合計").font(.caption).foregroundStyle(.secondary)
                        Text(Int(monthlyTotal).formatted(.currency(code: "JPY")))
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                        Text("年間 \(Int(monthlyTotal * 12).formatted(.currency(code: "JPY"))) ・ \(subs.filter { !$0.isPaused }.count)件")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if !byCategory.isEmpty {
                        Chart(byCategory) { c in
                            BarMark(x: .value("金額", c.cost), y: .value("カテゴリ", c.name))
                                .foregroundStyle(subColors[(subCategories.firstIndex(of: c.name) ?? 8) % subColors.count].gradient)
                                .annotation(position: .trailing) {
                                    Text(Int(c.cost).formatted(.currency(code: "JPY"))).font(.caption2)
                                }
                        }
                        .frame(height: CGFloat(byCategory.count) * 32 + 20)
                    }
                }

                Section("次の請求") {
                    ForEach(upcoming) { sub in
                        Button { editing = sub } label: { SubRow(sub: sub) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for i in offsets {
                            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [upcoming[i].uid.uuidString])
                            context.delete(upcoming[i])
                        }
                    }
                }

                let paused = subs.filter(\.isPaused)
                if !paused.isEmpty {
                    Section("一時停止中") {
                        ForEach(paused) { sub in
                            Button { editing = sub } label: { SubRow(sub: sub) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .overlay {
                if subs.isEmpty {
                    ContentUnavailableView("サブスクを登録しよう", systemImage: "creditcard",
                                           description: Text("毎月いくら払っているか一目でわかるよ"))
                }
            }
            .navigationTitle("サブスク管理")
            .toolbar {
                Button { showingNew = true } label: { Label("追加", systemImage: "plus") }
            }
            .sheet(isPresented: $showingNew) { SubEditor(sub: nil) }
            .sheet(item: $editing) { SubEditor(sub: $0) }
        }
    }
}

struct SubRow: View {
    let sub: SubItem

    var body: some View {
        HStack(spacing: 12) {
            Text(String(sub.name.prefix(1)))
                .font(.title2.bold())
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(sub.color.gradient, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(sub.name).font(.headline)
                Text("\(sub.category) ・ \(sub.cycle.rawValue)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(sub.price.formatted(.currency(code: "JPY"))).font(.headline.monospacedDigit())
                if !sub.isPaused {
                    let d = sub.daysUntilBilling
                    Text(d == 0 ? "今日" : d == 1 ? "明日" : "\(d)日後")
                        .font(.caption)
                        .foregroundStyle(d <= 3 ? Color.red : Color.secondary)
                }
            }
        }
        .opacity(sub.isPaused ? 0.5 : 1)
    }
}

struct SubEditor: View {
    let sub: SubItem?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var priceText = ""
    @State private var cycle: Cycle = .monthly
    @State private var startDate = Date()
    @State private var category = subCategories[0]
    @State private var remind = true
    @State private var paused = false
    @State private var memo = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("サービス名", text: $name)
                    HStack {
                        Text("¥")
                        TextField("金額", text: $priceText).keyboardType(.numberPad)
                    }
                    Picker("周期", selection: $cycle) {
                        ForEach(Cycle.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    DatePicker("初回請求日", selection: $startDate, displayedComponents: .date)
                    Picker("カテゴリ", selection: $category) {
                        ForEach(subCategories, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section {
                    Toggle("前日に通知", isOn: $remind)
                    Toggle("一時停止中", isOn: $paused)
                    TextField("メモ (解約方法など)", text: $memo, axis: .vertical)
                }
                if let sub {
                    Section {
                        LabeledContent("次回請求日", value: sub.nextBilling.formatted(date: .long, time: .omitted))
                        LabeledContent("これまでの支払い(概算)", value: totalPaid(sub).formatted(.currency(code: "JPY")))
                        Button("削除", role: .destructive) {
                            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [sub.uid.uuidString])
                            context.delete(sub)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(sub == nil ? "サブスクを追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save).disabled(name.isEmpty || Int(priceText) == nil)
                }
            }
            .onAppear {
                guard let sub else { return }
                name = sub.name
                priceText = "\(sub.price)"
                cycle = sub.cycle
                startDate = sub.startDate
                category = sub.category
                remind = sub.remind
                paused = sub.isPaused
                memo = sub.memo
            }
        }
    }

    private func totalPaid(_ sub: SubItem) -> Int {
        let cal = Calendar.current
        var count = 0
        var date = sub.startDate
        while date <= .now && count < 2000 {
            count += 1
            date = cal.date(byAdding: sub.cycle.component, value: count, to: sub.startDate) ?? .distantFuture
        }
        return count * sub.price
    }

    private func save() {
        let price = Int(priceText) ?? 0
        let colorIndex = subCategories.firstIndex(of: category) ?? 0
        let target: SubItem
        if let sub {
            target = sub
            target.name = name
            target.price = price
            target.cycleRaw = cycle.rawValue
            target.startDate = startDate
            target.category = category
            target.colorIndex = colorIndex
        } else {
            target = SubItem(name: name, price: price, cycle: cycle, startDate: startDate, category: category, colorIndex: colorIndex)
            context.insert(target)
        }
        target.remind = remind
        target.isPaused = paused
        target.memo = memo
        Notifier.schedule(target)
        dismiss()
    }
}
