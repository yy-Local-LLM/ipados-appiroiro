import SwiftUI

@main
struct DiceBoxApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

/// "2d6+3" "d20" "4d6-1" "3D10" のような記法をパース
struct DiceNotation: Equatable {
    var count: Int
    var sides: Int
    var modifier: Int

    init(count: Int, sides: Int, modifier: Int = 0) {
        self.count = count
        self.sides = sides
        self.modifier = modifier
    }

    init?(_ text: String) {
        let s = text.lowercased().replacingOccurrences(of: " ", with: "")
        guard let dIndex = s.firstIndex(of: "d") else { return nil }
        let countPart = s[..<dIndex]
        var rest = s[s.index(after: dIndex)...]
        var mod = 0
        if let signIndex = rest.firstIndex(where: { $0 == "+" || $0 == "-" }) {
            guard let m = Int(rest[signIndex...]) else { return nil }
            mod = m
            rest = rest[..<signIndex]
        }
        let c = countPart.isEmpty ? 1 : Int(countPart)
        guard let c, let sides = Int(rest), (1...100).contains(c), (2...1000).contains(sides) else { return nil }
        self.init(count: c, sides: sides, modifier: mod)
    }

    var description: String {
        let m = modifier == 0 ? "" : (modifier > 0 ? "+\(modifier)" : "\(modifier)")
        return "\(count)d\(sides)\(m)"
    }
}

struct RollResult: Identifiable {
    let id = UUID()
    let notation: DiceNotation
    let values: [Int]
    let date = Date()
    var total: Int { values.reduce(0, +) + notation.modifier }
}

struct ContentView: View {
    @State private var notation = DiceNotation(count: 2, sides: 6)
    @State private var customText = ""
    @State private var current: RollResult?
    @State private var history: [RollResult] = []
    @State private var rolling = false
    @State private var shake = 0.0
    @State private var displayValues: [Int] = [1, 1]

    private let presets = [4, 6, 8, 10, 12, 20, 100]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    diceArea
                    totalView
                    controls
                    historyView
                }
                .padding()
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(
                LinearGradient(colors: [Color.green.opacity(0.35), Color.green.opacity(0.1)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle("DiceBox")
        }
    }

    private var diceArea: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 12)], spacing: 12) {
            ForEach(Array(displayValues.enumerated()), id: \.offset) { index, value in
                DieView(value: value, sides: notation.sides)
                    .rotationEffect(.degrees(rolling ? Double((index * 37) % 50 - 25) + shake : 0))
                    .scaleEffect(rolling ? 0.9 : 1)
            }
        }
        .frame(minHeight: 160)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .onTapGesture { roll() }
    }

    private var totalView: some View {
        VStack(spacing: 4) {
            Text(current.map { "\($0.total)" } ?? "-")
                .font(.system(size: 72, weight: .heavy, design: .rounded))
                .contentTransition(.numericText())
            Text(notation.description)
                .font(.headline)
                .foregroundStyle(.secondary)
            if let current, notation.sides == 20, notation.count == 1 {
                if current.values.first == 20 {
                    Text("✨ クリティカル！").font(.title2.bold()).foregroundStyle(.orange)
                } else if current.values.first == 1 {
                    Text("💀 ファンブル…").font(.title2.bold()).foregroundStyle(.red)
                }
            }
        }
    }

    private var controls: some View {
        VStack(spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(presets, id: \.self) { s in
                        Button("d\(s)") {
                            notation.sides = s
                            displayValues = Array(repeating: 1, count: notation.count)
                        }
                        .buttonStyle(.bordered)
                        .tint(notation.sides == s ? .green : .gray)
                    }
                }
            }
            HStack {
                Stepper("個数: \(notation.count)", value: $notation.count, in: 1...20)
                    .onChange(of: notation.count) { _, n in displayValues = Array(repeating: 1, count: n) }
            }
            HStack {
                Stepper("修正値: \(notation.modifier >= 0 ? "+" : "")\(notation.modifier)", value: $notation.modifier, in: -20...20)
            }
            HStack {
                TextField("例: 3d6+2", text: $customText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("セット") {
                    if let n = DiceNotation(customText) {
                        notation = n
                        displayValues = Array(repeating: 1, count: n.count)
                    }
                }
                .disabled(DiceNotation(customText) == nil)
            }
            Button {
                roll()
            } label: {
                Label("振る", systemImage: "dice.fill")
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .disabled(rolling)
            .sensoryFeedback(.impact(weight: .heavy), trigger: current?.id)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var historyView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("履歴").font(.headline)
            ForEach(history.prefix(20)) { r in
                HStack {
                    Text(r.notation.description).font(.subheadline.bold()).frame(width: 80, alignment: .leading)
                    Text(r.values.map(String.init).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Text("\(r.total)").font(.headline).monospacedDigit()
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private func roll() {
        guard !rolling else { return }
        rolling = true
        Task { @MainActor in
            for i in 0..<10 {
                withAnimation(.easeInOut(duration: 0.06)) {
                    displayValues = (0..<notation.count).map { _ in Int.random(in: 1...notation.sides) }
                    shake = i.isMultiple(of: 2) ? 12 : -12
                }
                try? await Task.sleep(for: .milliseconds(60))
            }
            let values = (0..<notation.count).map { _ in Int.random(in: 1...notation.sides) }
            let result = RollResult(notation: notation, values: values)
            withAnimation(.spring(duration: 0.4, bounce: 0.5)) {
                displayValues = values
                current = result
                rolling = false
                shake = 0
            }
            history.insert(result, at: 0)
        }
    }
}

struct DieView: View {
    let value: Int
    let sides: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(.white)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
            if sides == 6 {
                PipsView(value: value)
                    .padding(12)
            } else {
                Text("\(value)")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
            }
        }
        .frame(width: 72, height: 72)
    }
}

struct PipsView: View {
    let value: Int

    private var positions: [(Double, Double)] {
        switch value {
        case 1: [(0.5, 0.5)]
        case 2: [(0.2, 0.2), (0.8, 0.8)]
        case 3: [(0.2, 0.2), (0.5, 0.5), (0.8, 0.8)]
        case 4: [(0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8)]
        case 5: [(0.2, 0.2), (0.8, 0.2), (0.5, 0.5), (0.2, 0.8), (0.8, 0.8)]
        default: [(0.2, 0.2), (0.8, 0.2), (0.2, 0.5), (0.8, 0.5), (0.2, 0.8), (0.8, 0.8)]
        }
    }

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(positions.enumerated()), id: \.offset) { _, p in
                Circle()
                    .fill(value == 1 ? Color.red : Color.black)
                    .frame(width: geo.size.width * (value == 1 ? 0.3 : 0.2))
                    .position(x: geo.size.width * p.0, y: geo.size.height * p.1)
            }
        }
    }
}
