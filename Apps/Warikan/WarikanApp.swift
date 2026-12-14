import SwiftUI

@main
struct WarikanApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct Member: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var weight: Double // 傾斜の重み (1.0 = 標準)
}

enum Rounding: Int, CaseIterable, Identifiable {
    case one = 1, ten = 10, hundred = 100, thousand = 1000
    var id: Int { rawValue }
    var label: String { "\(rawValue)円単位" }
}

struct ContentView: View {
    @State private var totalText = ""
    @State private var tipPercent = 0.0
    @State private var rounding: Rounding = .hundred
    @State private var members: [Member] = [
        Member(name: "幹事", weight: 1),
        Member(name: "Aさん", weight: 1),
        Member(name: "Bさん", weight: 1),
    ]
    @State private var organizerIndex = 0
    @FocusState private var focused: Bool

    private var total: Double { Double(totalText) ?? 0 }
    private var grandTotal: Double { (total * (1 + tipPercent / 100)).rounded() }
    private var weightSum: Double { members.reduce(0) { $0 + $1.weight } }

    /// 各メンバーの支払額 (端数は幹事が調整)
    private var shares: [Int] {
        guard weightSum > 0, !members.isEmpty else { return [] }
        let unit = Double(rounding.rawValue)
        var result = members.map { m -> Int in
            let raw = grandTotal * m.weight / weightSum
            return Int((raw / unit).rounded(.up) * unit)
        }
        // 幹事以外は切り上げ、幹事が差額を負担 (多く集まった場合は幹事の負担が減る)
        let others = result.enumerated().filter { $0.offset != organizerIndex }.reduce(0) { $0 + $1.element }
        if organizerIndex < result.count {
            result[organizerIndex] = Int(grandTotal) - others
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("合計金額") {
                    HStack {
                        Text("¥").font(.title.bold()).foregroundStyle(.secondary)
                        TextField("0", text: $totalText)
                            .keyboardType(.numberPad)
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .focused($focused)
                    }
                    VStack(alignment: .leading) {
                        Text("サービス料・チップ: \(Int(tipPercent))%")
                        Slider(value: $tipPercent, in: 0...30, step: 1)
                    }
                    Picker("丸め", selection: $rounding) {
                        ForEach(Rounding.allCases) { Text($0.label).tag($0) }
                    }
                }

                Section {
                    ForEach($members) { $member in
                        let index = members.firstIndex(of: member) ?? 0
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                TextField("名前", text: $member.name)
                                    .font(.headline)
                                if index == organizerIndex {
                                    Text("幹事")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2), in: Capsule())
                                }
                                Spacer()
                                if index < shares.count {
                                    Text(shares[index].formatted(.currency(code: "JPY")))
                                        .font(.title3.bold())
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                }
                            }
                            HStack {
                                Text("比率 ×\(member.weight, specifier: "%.1f")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 80, alignment: .leading)
                                Slider(value: $member.weight, in: 0...3, step: 0.1)
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button("幹事にする") { organizerIndex = index }
                                .tint(.orange)
                        }
                    }
                    .onDelete { offsets in
                        members.remove(atOffsets: offsets)
                        organizerIndex = min(organizerIndex, max(members.count - 1, 0))
                    }
                    Button {
                        withAnimation {
                            members.append(Member(name: "メンバー\(members.count + 1)", weight: 1))
                        }
                    } label: {
                        Label("メンバーを追加", systemImage: "person.badge.plus")
                    }
                } header: {
                    Text("メンバー (\(members.count)人)")
                } footer: {
                    Text("比率を上げると多めに払う傾斜割り勘になるよ。左スワイプで幹事を変更、端数は幹事が調整。")
                }

                if !shares.isEmpty && total > 0 {
                    Section("まとめ") {
                        LabeledContent("請求額", value: Int(grandTotal).formatted(.currency(code: "JPY")))
                        LabeledContent("集金合計", value: shares.reduce(0, +).formatted(.currency(code: "JPY")))
                        ShareLink(item: summaryText) {
                            Label("LINEなどで共有", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle("割り勘")
            .animation(.default, value: shares)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") { focused = false }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("リセット") {
                        totalText = ""
                        tipPercent = 0
                        for i in members.indices { members[i].weight = 1 }
                    }
                }
            }
        }
    }

    private var summaryText: String {
        var lines = ["💴 割り勘結果", "合計: \(Int(grandTotal).formatted(.currency(code: "JPY")))"]
        for (m, s) in zip(members, shares) {
            lines.append("・\(m.name): \(s.formatted(.currency(code: "JPY")))")
        }
        return lines.joined(separator: "\n")
    }
}
