import SwiftUI
import Charts

@main
struct LoanCalcApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                LoanView()
                    .tabItem { Label("ローン", systemImage: "house") }
                SavingsView()
                    .tabItem { Label("積立", systemImage: "chart.line.uptrend.xyaxis") }
            }
        }
    }
}

func yen(_ v: Double) -> String {
    Int(v.rounded()).formatted(.currency(code: "JPY"))
}

func manYen(_ v: Double) -> String {
    String(format: "%.0f万円", v / 10_000)
}

// MARK: - Loan

enum RepaymentMethod: String, CaseIterable, Identifiable {
    case equalPayment = "元利均等"
    case equalPrincipal = "元金均等"
    var id: String { rawValue }
}

struct PaymentRow: Identifiable {
    let month: Int
    let payment: Double
    let principal: Double
    let interest: Double
    let balance: Double
    var id: Int { month }
}

func schedule(principal: Double, annualRate: Double, years: Int, method: RepaymentMethod, bonusRatio: Double = 0) -> [PaymentRow] {
    let n = years * 12
    guard n > 0, principal > 0 else { return [] }
    let r = annualRate / 100 / 12
    var balance = principal
    var rows: [PaymentRow] = []
    rows.reserveCapacity(n)
    let monthlyEqual: Double = r == 0 ? principal / Double(n) : principal * r * pow(1 + r, Double(n)) / (pow(1 + r, Double(n)) - 1)
    for m in 1...n {
        let interest = balance * r
        let principalPart: Double
        let payment: Double
        switch method {
        case .equalPayment:
            payment = monthlyEqual
            principalPart = min(balance, payment - interest)
        case .equalPrincipal:
            principalPart = min(balance, principal / Double(n))
            payment = principalPart + interest
        }
        balance = max(0, balance - principalPart)
        rows.append(PaymentRow(month: m, payment: payment, principal: principalPart, interest: interest, balance: balance))
    }
    return rows
}

struct LoanView: View {
    @AppStorage("loanAmount") private var amountMan = 3000.0
    @AppStorage("loanRate") private var rate = 0.8
    @AppStorage("loanYears") private var years = 35
    @State private var method: RepaymentMethod = .equalPayment
    @State private var showTable = false

    private var rows: [PaymentRow] { schedule(principal: amountMan * 10_000, annualRate: rate, years: years, method: method) }
    private var totalPayment: Double { rows.reduce(0) { $0 + $1.payment } }
    private var totalInterest: Double { rows.reduce(0) { $0 + $1.interest } }
    private var yearly: [PaymentRow] { rows.filter { $0.month % 12 == 0 || $0.month == 1 } }

    var body: some View {
        NavigationStack {
            Form {
                Section("借入条件") {
                    VStack(alignment: .leading) {
                        Text("借入額: \(Int(amountMan))万円").bold()
                        Slider(value: $amountMan, in: 100...10_000, step: 50)
                    }
                    VStack(alignment: .leading) {
                        Text("金利: \(rate, specifier: "%.3f")%").bold()
                        Slider(value: $rate, in: 0...5, step: 0.005)
                    }
                    Stepper("返済期間: \(years)年", value: $years, in: 1...50)
                    Picker("返済方法", selection: $method) {
                        ForEach(RepaymentMethod.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("結果") {
                    if let first = rows.first {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(method == .equalPayment ? "毎月の返済額" : "初回の返済額")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(yen(first.payment))
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundStyle(.blue)
                            if method == .equalPrincipal, let last = rows.last {
                                Text("最終回: \(yen(last.payment))").font(.caption)
                            }
                        }
                    }
                    LabeledContent("総返済額", value: manYen(totalPayment))
                    LabeledContent("利息総額", value: manYen(totalInterest))
                    LabeledContent("利息の割合", value: String(format: "%.1f%%", totalInterest / max(totalPayment, 1) * 100))
                }

                Section("残高の推移") {
                    Chart(yearly) { row in
                        AreaMark(x: .value("年", Double(row.month) / 12), y: .value("残高", row.balance / 10_000))
                            .foregroundStyle(Color.blue.opacity(0.3).gradient)
                        LineMark(x: .value("年", Double(row.month) / 12), y: .value("残高", row.balance / 10_000))
                    }
                    .chartXAxisLabel("年")
                    .chartYAxisLabel("万円")
                    .frame(height: 200)
                }

                Section("元金と利息の内訳") {
                    Chart {
                        SectorMark(angle: .value("金額", amountMan * 10_000), innerRadius: .ratio(0.6))
                            .foregroundStyle(by: .value("種類", "元金"))
                        SectorMark(angle: .value("金額", totalInterest), innerRadius: .ratio(0.6))
                            .foregroundStyle(by: .value("種類", "利息"))
                    }
                    .frame(height: 180)
                }

                Section {
                    DisclosureGroup("返済予定表 (年ごと)", isExpanded: $showTable) {
                        ForEach(rows.filter { $0.month % 12 == 0 }) { row in
                            HStack {
                                Text("\(row.month / 12)年目").frame(width: 60, alignment: .leading)
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text("残高 \(manYen(row.balance))").font(.caption.monospacedDigit())
                                    Text("月額 \(yen(row.payment))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("ローン計算")
        }
    }
}

// MARK: - Savings

struct SavingsPoint: Identifiable {
    let year: Int
    let principal: Double
    let total: Double
    var id: Int { year }
}

struct SavingsView: View {
    @AppStorage("initial") private var initialMan = 100.0
    @AppStorage("monthly") private var monthlyMan = 3.0
    @AppStorage("savingsRate") private var rate = 5.0
    @AppStorage("savingsYears") private var years = 20
    @State private var targetMan = 2000.0

    private var points: [SavingsPoint] {
        let r = rate / 100 / 12
        var total = initialMan * 10_000
        var principal = total
        var result = [SavingsPoint(year: 0, principal: principal, total: total)]
        for m in 1...(years * 12) {
            total = total * (1 + r) + monthlyMan * 10_000
            principal += monthlyMan * 10_000
            if m % 12 == 0 { result.append(SavingsPoint(year: m / 12, principal: principal, total: total)) }
        }
        return result
    }

    /// 目標額に必要な毎月の積立額
    private var requiredMonthly: Double {
        let r = rate / 100 / 12
        let n = Double(years * 12)
        let fvInitial = initialMan * 10_000 * pow(1 + r, n)
        let need = targetMan * 10_000 - fvInitial
        guard need > 0 else { return 0 }
        return r == 0 ? need / n : need * r / (pow(1 + r, n) - 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("条件") {
                    Stepper("初期投資: \(Int(initialMan))万円", value: $initialMan, in: 0...10_000, step: 10)
                    Stepper("毎月の積立: \(monthlyMan, specifier: "%.1f")万円", value: $monthlyMan, in: 0...100, step: 0.5)
                    VStack(alignment: .leading) {
                        Text("想定利回り (年): \(rate, specifier: "%.1f")%").bold()
                        Slider(value: $rate, in: 0...15, step: 0.1)
                    }
                    Stepper("期間: \(years)年", value: $years, in: 1...60)
                }
                if let last = points.last {
                    Section("\(years)年後") {
                        Text(manYen(last.total))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(.green)
                        LabeledContent("元本", value: manYen(last.principal))
                        LabeledContent("運用益", value: manYen(last.total - last.principal))
                    }
                }
                Section("推移") {
                    Chart(points) { p in
                        LineMark(x: .value("年", p.year), y: .value("万円", p.total / 10_000))
                            .foregroundStyle(by: .value("種類", "評価額"))
                            .lineStyle(StrokeStyle(lineWidth: 3))
                        LineMark(x: .value("年", p.year), y: .value("万円", p.principal / 10_000))
                            .foregroundStyle(by: .value("種類", "元本"))
                            .lineStyle(StrokeStyle(lineWidth: 2, dash: [4]))
                    }
                    .chartForegroundStyleScale(["評価額": Color.green, "元本": Color.blue])
                    .frame(height: 220)
                }
                Section("目標から逆算") {
                    Stepper("目標額: \(Int(targetMan))万円", value: $targetMan, in: 100...100_000, step: 100)
                    LabeledContent("必要な毎月の積立", value: yen(requiredMonthly))
                }
            }
            .navigationTitle("積立シミュレーター")
        }
    }
}
