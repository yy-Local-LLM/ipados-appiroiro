import SwiftUI
import SwiftData
import Charts

@main
struct BodyCalcApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                CalculatorView()
                    .tabItem { Label("計算", systemImage: "figure.stand") }
                WeightLogView()
                    .tabItem { Label("体重記録", systemImage: "chart.xyaxis.line") }
            }
        }
        .modelContainer(for: WeightEntry.self)
    }
}

@Model
final class WeightEntry {
    var weight: Double
    var date: Date
    init(weight: Double, date: Date = .now) {
        self.weight = weight
        self.date = date
    }
}

enum Sex: String, CaseIterable, Identifiable {
    case male = "男性", female = "女性"
    var id: String { rawValue }
}

enum Activity: Double, CaseIterable, Identifiable {
    case low = 1.2, light = 1.375, moderate = 1.55, high = 1.725, athlete = 1.9
    var id: Double { rawValue }
    var label: String {
        switch self {
        case .low: "ほぼ運動しない"
        case .light: "軽い運動 (週1〜3)"
        case .moderate: "中程度 (週3〜5)"
        case .high: "激しい (週6〜7)"
        case .athlete: "アスリート"
        }
    }
}

struct CalculatorView: View {
    @AppStorage("height") private var height = 170.0
    @AppStorage("weight") private var weight = 65.0
    @AppStorage("age") private var age = 30
    @AppStorage("sex") private var sex: Sex.RawValue = Sex.male.rawValue
    @AppStorage("activity") private var activity = Activity.light.rawValue

    private var bmi: Double { weight / pow(height / 100, 2) }
    private var idealWeight: Double { 22 * pow(height / 100, 2) }

    /// Mifflin-St Jeor 式
    private var bmr: Double {
        let base = 10 * weight + 6.25 * height - 5 * Double(age)
        return sex == Sex.male.rawValue ? base + 5 : base - 161
    }
    private var tdee: Double { bmr * activity }

    private var bmiCategory: (String, Color) {
        switch bmi {
        case ..<18.5: ("低体重", .blue)
        case ..<25: ("普通体重", .green)
        case ..<30: ("肥満 (1度)", .orange)
        case ..<35: ("肥満 (2度)", .red)
        case ..<40: ("肥満 (3度)", .red)
        default: ("肥満 (4度)", .purple)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("あなたの情報") {
                    Picker("性別", selection: $sex) {
                        ForEach(Sex.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    Stepper("年齢: \(age)歳", value: $age, in: 10...100)
                    VStack(alignment: .leading) {
                        Text("身長: \(height, specifier: "%.1f") cm")
                        Slider(value: $height, in: 120...210, step: 0.5)
                    }
                    VStack(alignment: .leading) {
                        Text("体重: \(weight, specifier: "%.1f") kg")
                        Slider(value: $weight, in: 30...150, step: 0.1)
                    }
                    Picker("活動レベル", selection: $activity) {
                        ForEach(Activity.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                }

                Section("BMI") {
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(format: "%.1f", bmi))
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundStyle(bmiCategory.1)
                        Text(bmiCategory.0).font(.title3)
                    }
                    BMIGauge(bmi: bmi)
                    LabeledContent("標準体重 (BMI 22)", value: String(format: "%.1f kg", idealWeight))
                    LabeledContent("標準体重との差", value: String(format: "%+.1f kg", weight - idealWeight))
                    LabeledContent("美容体重 (BMI 20)", value: String(format: "%.1f kg", 20 * pow(height / 100, 2)))
                }

                Section {
                    LabeledContent("基礎代謝 (BMR)", value: "\(Int(bmr)) kcal")
                    LabeledContent("1日の消費カロリー", value: "\(Int(tdee)) kcal")
                    LabeledContent("減量目安 (-0.5kg/週)", value: "\(Int(tdee - 550)) kcal")
                    LabeledContent("増量目安 (+0.5kg/週)", value: "\(Int(tdee + 550)) kcal")
                } header: {
                    Text("カロリー")
                } footer: {
                    Text("Mifflin-St Jeor式による推定値です。医療上の判断には専門家に相談してください。")
                }
            }
            .navigationTitle("からだ計算")
        }
    }
}

struct BMIGauge: View {
    let bmi: Double
    private let range = 15.0...40.0
    private let stops: [(Double, Color)] = [(18.5, .blue), (25, .green), (30, .orange), (40, .red)]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let pos = (min(max(bmi, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
            ZStack(alignment: .leading) {
                HStack(spacing: 2) {
                    ForEach(Array(stops.enumerated()), id: \.offset) { i, stop in
                        let lower = i == 0 ? range.lowerBound : stops[i - 1].0
                        Rectangle()
                            .fill(stop.1.gradient)
                            .frame(width: max(0, w * (stop.0 - lower) / (range.upperBound - range.lowerBound) - 2))
                    }
                }
                .clipShape(Capsule())
                Image(systemName: "arrowtriangle.down.fill")
                    .offset(x: w * pos - 8, y: -16)
            }
        }
        .frame(height: 14)
        .padding(.top, 16)
    }
}

struct WeightLogView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WeightEntry.date) private var entries: [WeightEntry]
    @AppStorage("weight") private var latestWeight = 65.0
    @AppStorage("goalWeight") private var goal = 60.0
    @State private var input = 65.0
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            List {
                if entries.count >= 2 {
                    Section {
                        Chart {
                            ForEach(entries) { e in
                                LineMark(x: .value("日付", e.date), y: .value("体重", e.weight))
                                    .interpolationMethod(.catmullRom)
                                PointMark(x: .value("日付", e.date), y: .value("体重", e.weight))
                                    .symbolSize(30)
                            }
                            RuleMark(y: .value("目標", goal))
                                .foregroundStyle(.green)
                                .lineStyle(StrokeStyle(dash: [5]))
                                .annotation(position: .top, alignment: .leading) {
                                    Text("目標 \(goal, specifier: "%.1f")kg").font(.caption2).foregroundStyle(.green)
                                }
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 220)
                        .padding(.vertical)
                        if let first = entries.first, let last = entries.last {
                            LabeledContent("変化", value: String(format: "%+.1f kg", last.weight - first.weight))
                            LabeledContent("目標まで", value: String(format: "%.1f kg", last.weight - goal))
                        }
                    }
                }
                Section("記録する") {
                    Stepper(String(format: "%.1f kg", input), value: $input, in: 30...200, step: 0.1)
                    DatePicker("日付", selection: $date, displayedComponents: .date)
                    Stepper(String(format: "目標: %.1f kg", goal), value: $goal, in: 30...200, step: 0.5)
                    Button("記録") {
                        context.insert(WeightEntry(weight: input, date: date))
                        latestWeight = input
                    }
                }
                Section("履歴") {
                    ForEach(entries.reversed()) { e in
                        LabeledContent(e.date.formatted(date: .abbreviated, time: .omitted), value: String(format: "%.1f kg", e.weight))
                    }
                    .onDelete { offsets in
                        let list = Array(entries.reversed())
                        for i in offsets { context.delete(list[i]) }
                    }
                }
            }
            .navigationTitle("体重記録")
            .onAppear { input = entries.last?.weight ?? latestWeight }
        }
    }
}
