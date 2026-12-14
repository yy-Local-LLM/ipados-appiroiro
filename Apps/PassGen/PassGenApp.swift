import SwiftUI

@main
struct PassGenApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum Mode: String, CaseIterable, Identifiable {
    case random = "ランダム"
    case passphrase = "パスフレーズ"
    case pin = "PIN"
    var id: String { rawValue }
}

struct Generator {
    static let upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    static let lower = "abcdefghijklmnopqrstuvwxyz"
    static let digits = "0123456789"
    static let symbols = "!@#$%^&*()-_=+[]{};:,.<>?/~"
    static let ambiguous: Set<Character> = ["0", "O", "o", "1", "l", "I", "|"]

    static let words = [
        "apple", "river", "cloud", "tiger", "piano", "orbit", "maple", "candle", "silver", "forest",
        "rocket", "garden", "violet", "summer", "winter", "ocean", "falcon", "pepper", "copper", "meadow",
        "thunder", "pixel", "lantern", "harbor", "breeze", "canyon", "marble", "velvet", "comet", "willow",
        "sakura", "kumo", "yama", "umi", "hoshi", "tsuki", "kaze", "hana", "mori", "sora",
        "banana", "cactus", "dragon", "ember", "glacier", "hazel", "island", "jungle", "koala", "lemon",
        "mango", "nectar", "olive", "panda", "quartz", "raven", "salmon", "tulip", "umbra", "walnut",
    ]

    static func random(length: Int, useUpper: Bool, useLower: Bool, useDigits: Bool, useSymbols: Bool, avoidAmbiguous: Bool) -> String {
        var pools: [[Character]] = []
        if useUpper { pools.append(Array(upper)) }
        if useLower { pools.append(Array(lower)) }
        if useDigits { pools.append(Array(digits)) }
        if useSymbols { pools.append(Array(symbols)) }
        if avoidAmbiguous { pools = pools.map { $0.filter { !ambiguous.contains($0) } } }
        pools = pools.filter { !$0.isEmpty }
        guard !pools.isEmpty else { return "" }
        var rng = SystemRandomNumberGenerator()
        // 各種類を最低1文字ずつ含める
        var chars: [Character] = pools.map { $0.randomElement(using: &rng)! }
        let all = pools.flatMap { $0 }
        while chars.count < length { chars.append(all.randomElement(using: &rng)!) }
        chars.shuffle(using: &rng)
        return String(chars.prefix(length))
    }

    static func passphrase(words count: Int, separator: String, capitalize: Bool, addNumber: Bool) -> String {
        var rng = SystemRandomNumberGenerator()
        var list = (0..<count).map { _ in words.randomElement(using: &rng)! }
        if capitalize { list = list.map { $0.prefix(1).uppercased() + $0.dropFirst() } }
        if addNumber { list.append(String(Int.random(in: 10...99, using: &rng))) }
        return list.joined(separator: separator)
    }

    static func pin(length: Int) -> String {
        var rng = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in Array(digits).randomElement(using: &rng)! })
    }

    /// おおよそのエントロピー (bit)
    static func entropy(_ password: String, mode: Mode, poolSize: Int, wordCount: Int) -> Double {
        switch mode {
        case .random: Double(password.count) * log2(Double(max(poolSize, 1)))
        case .passphrase: Double(wordCount) * log2(Double(words.count))
        case .pin: Double(password.count) * log2(10)
        }
    }
}

struct ContentView: View {
    @State private var mode: Mode = .random
    @State private var length = 16.0
    @State private var useUpper = true
    @State private var useLower = true
    @State private var useDigits = true
    @State private var useSymbols = true
    @State private var avoidAmbiguous = false
    @State private var wordCount = 4.0
    @State private var separator = "-"
    @State private var capitalize = true
    @State private var addNumber = true
    @State private var password = ""
    @State private var history: [String] = []
    @State private var copied = false

    private var poolSize: Int {
        var n = 0
        if useUpper { n += 26 }
        if useLower { n += 26 }
        if useDigits { n += 10 }
        if useSymbols { n += Generator.symbols.count }
        return n
    }

    private var bits: Double { Generator.entropy(password, mode: mode, poolSize: poolSize, wordCount: Int(wordCount)) }

    private var strength: (String, Color, Double) {
        switch bits {
        case ..<28: ("とても弱い", .red, 0.15)
        case ..<36: ("弱い", .orange, 0.35)
        case ..<60: ("ふつう", .yellow, 0.55)
        case ..<128: ("強い", .green, 0.8)
        default: ("最強", .blue, 1)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(password.isEmpty ? "-" : password)
                        .font(.system(.title2, design: .monospaced).bold())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, minHeight: 80)
                        .multilineTextAlignment(.center)
                        .contentTransition(.numericText())
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("強度: \(strength.0)").foregroundStyle(strength.1).bold()
                            Spacer()
                            Text("\(Int(bits)) bit").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        ProgressView(value: strength.2).tint(strength.1)
                    }
                    HStack {
                        Button {
                            generate()
                        } label: {
                            Label("生成", systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            UIPasteboard.general.string = password
                            copied = true
                        } label: {
                            Label(copied ? "コピー済" : "コピー", systemImage: copied ? "checkmark" : "doc.on.doc").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .sensoryFeedback(.success, trigger: copied)
                    }
                }

                Section("種類") {
                    Picker("モード", selection: $mode) {
                        ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                switch mode {
                case .random:
                    Section("オプション") {
                        VStack(alignment: .leading) {
                            Text("長さ: \(Int(length))文字")
                            Slider(value: $length, in: 4...64, step: 1)
                        }
                        Toggle("大文字 (A-Z)", isOn: $useUpper)
                        Toggle("小文字 (a-z)", isOn: $useLower)
                        Toggle("数字 (0-9)", isOn: $useDigits)
                        Toggle("記号 (!@#…)", isOn: $useSymbols)
                        Toggle("紛らわしい文字を除く (0 O 1 l I)", isOn: $avoidAmbiguous)
                    }
                case .passphrase:
                    Section("オプション") {
                        Stepper("単語数: \(Int(wordCount))", value: $wordCount, in: 3...10)
                        Picker("区切り", selection: $separator) {
                            Text("-").tag("-")
                            Text("_").tag("_")
                            Text(".").tag(".")
                            Text("空白").tag(" ")
                        }
                        Toggle("先頭を大文字", isOn: $capitalize)
                        Toggle("数字を追加", isOn: $addNumber)
                    }
                case .pin:
                    Section("オプション") {
                        Stepper("桁数: \(Int(length))", value: $length, in: 4...12)
                    }
                }

                if !history.isEmpty {
                    Section("履歴 (このセッションのみ)") {
                        ForEach(history, id: \.self) { p in
                            Text(p).font(.caption.monospaced())
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .navigationTitle("パスワード生成")
            .onAppear(perform: generate)
            .onChange(of: mode) { _, m in
                if m == .pin { length = 6 } else if m == .random { length = 16 }
                generate()
            }
            .onChange(of: [length, wordCount]) { _, _ in generate() }
            .onChange(of: [useUpper, useLower, useDigits, useSymbols, avoidAmbiguous, capitalize, addNumber]) { _, _ in generate() }
            .onChange(of: separator) { _, _ in generate() }
        }
    }

    private func generate() {
        let newValue: String
        switch mode {
        case .random:
            newValue = Generator.random(length: Int(length), useUpper: useUpper, useLower: useLower,
                                        useDigits: useDigits, useSymbols: useSymbols, avoidAmbiguous: avoidAmbiguous)
        case .passphrase:
            newValue = Generator.passphrase(words: Int(wordCount), separator: separator, capitalize: capitalize, addNumber: addNumber)
        case .pin:
            newValue = Generator.pin(length: Int(length))
        }
        withAnimation { password = newValue }
        copied = false
        if !newValue.isEmpty {
            history.insert(newValue, at: 0)
            history = Array(history.prefix(10))
        }
    }
}
