import SwiftUI

@main
struct RouletteApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct Slot: Identifiable, Codable, Hashable {
    var id = UUID()
    var label: String
    var weight: Double = 1
}

let wheelColors: [Color] = [.red, .orange, .yellow, .green, .mint, .teal, .blue, .indigo, .purple, .pink]

struct WheelSlice: Shape {
    let start: Angle
    let end: Angle

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.move(to: c)
        p.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
        p.closeSubpath()
        return p
    }
}

struct ContentView: View {
    @AppStorage("slots") private var slotsData = Data()
    @State private var slots: [Slot] = []
    @State private var rotation = 0.0
    @State private var spinning = false
    @State private var result: Slot?
    @State private var newLabel = ""
    @State private var removeWinner = false
    @State private var history: [String] = []

    private var totalWeight: Double { slots.reduce(0) { $0 + $1.weight } }

    /// 各スロットの開始・終了角度 (度、上から時計回り)
    private var ranges: [(slot: Slot, start: Double, end: Double)] {
        var acc = 0.0
        return slots.map { s in
            let span = s.weight / max(totalWeight, 0.0001) * 360
            defer { acc += span }
            return (s, acc, acc + span)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    wheel
                    resultView
                    editor
                }
                .padding()
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("ルーレット")
            .onAppear(perform: load)
            .onChange(of: slots) { _, s in slotsData = (try? JSONEncoder().encode(s)) ?? Data() }
        }
    }

    private var wheel: some View {
        ZStack {
            ZStack {
                ForEach(Array(ranges.enumerated()), id: \.element.slot.id) { i, item in
                    // SwiftUI の角度は右=0°なので -90° して上を 0° にする
                    WheelSlice(start: .degrees(item.start - 90), end: .degrees(item.end - 90))
                        .fill(wheelColors[i % wheelColors.count].gradient)
                    let mid = (item.start + item.end) / 2
                    Text(item.slot.label)
                        .font(.system(size: slots.count > 12 ? 11 : 15, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(radius: 1)
                        .lineLimit(1)
                        .frame(width: 110, alignment: .trailing)
                        .offset(x: 60)
                        .rotationEffect(.degrees(mid - 90))
                }
                Circle().stroke(.white, lineWidth: 4)
            }
            .rotationEffect(.degrees(rotation))
            Circle()
                .fill(.white)
                .frame(width: 54, height: 54)
                .shadow(radius: 4)
                .overlay(
                    Button(action: spin) {
                        Text("GO").font(.headline.bold())
                    }
                    .disabled(spinning || slots.count < 2)
                )
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 36))
                .foregroundStyle(.primary)
                .shadow(radius: 2)
                .offset(y: -170)
        }
        .frame(width: 320, height: 340)
        .padding(.top, 20)
        .sensoryFeedback(.success, trigger: result)
    }

    private var resultView: some View {
        VStack(spacing: 8) {
            if let result {
                Text("🎉 \(result.label)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .transition(.scale.combined(with: .opacity))
            } else {
                Text(spinning ? "回転中…" : "GOを押してね").foregroundStyle(.secondary)
            }
            if !history.isEmpty {
                Text("履歴: " + history.prefix(8).joined(separator: " → "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 70)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("項目 (\(slots.count))").font(.headline)
                Spacer()
                Menu("テンプレート") {
                    Button("ランチ") { slots = ["ラーメン", "カレー", "寿司", "パスタ", "定食", "ハンバーガー"].map { Slot(label: $0) } }
                    Button("じゃんけん") { slots = ["グー", "チョキ", "パー"].map { Slot(label: $0) } }
                    Button("数字 1〜10") { slots = (1...10).map { Slot(label: "\($0)") } }
                    Button("YES / NO") { slots = ["YES", "NO"].map { Slot(label: $0) } }
                    Button("当たり / はずれ") { slots = [Slot(label: "当たり", weight: 1), Slot(label: "はずれ", weight: 4)] }
                }
            }
            HStack {
                TextField("項目を追加", text: $newLabel)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addSlot)
                Button("追加", action: addSlot).buttonStyle(.bordered).disabled(newLabel.isEmpty)
            }
            Toggle("当たった項目をリストから外す", isOn: $removeWinner)
            ForEach($slots) { $slot in
                HStack {
                    Circle()
                        .fill(wheelColors[(slots.firstIndex(of: slot) ?? 0) % wheelColors.count])
                        .frame(width: 14)
                    TextField("名前", text: $slot.label)
                    Stepper("×\(Int(slot.weight))", value: $slot.weight, in: 1...10)
                        .fixedSize()
                        .font(.caption)
                    Button {
                        slots.removeAll { $0.id == slot.id }
                    } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func addSlot() {
        let t = newLabel.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        slots.append(Slot(label: t))
        newLabel = ""
    }

    private func load() {
        slots = (try? JSONDecoder().decode([Slot].self, from: slotsData)) ?? ["A", "B", "C", "D"].map { Slot(label: $0) }
    }

    private func spin() {
        guard !spinning, slots.count >= 2 else { return }
        spinning = true
        withAnimation { result = nil }
        // 当選位置を先に決めてから、そこに止まるように回転量を計算
        let target = Double.random(in: 0..<360)
        let current = rotation.truncatingRemainder(dividingBy: 360)
        // 回転後に上(0°)に来るホイール上の角度 = (360 - finalRotation) mod 360
        var delta = (360 - target) - current
        if delta < 0 { delta += 360 }
        let total = delta + 360 * Double(Int.random(in: 5...8))
        withAnimation(.timingCurve(0.1, 0.8, 0.2, 1, duration: 4)) {
            rotation += total
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4.1))
            let winner = ranges.first { target >= $0.start && target < $0.end }?.slot ?? slots[0]
            withAnimation(.spring) { result = winner }
            history.insert(winner.label, at: 0)
            spinning = false
            if removeWinner && slots.count > 2 {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation { slots.removeAll { $0.id == winner.id } }
            }
        }
    }
}
