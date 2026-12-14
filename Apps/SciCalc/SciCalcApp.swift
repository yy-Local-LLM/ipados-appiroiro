import SwiftUI

@main
struct SciCalcApp: App {
    var body: some Scene {
        WindowGroup {
            CalculatorView()
        }
    }
}

struct HistoryItem: Identifiable, Codable, Hashable {
    var id = UUID()
    let expression: String
    let result: String
}

enum KeyKind {
    case digit, op, function, action, equals
}

struct Key: Hashable {
    let label: String
    let insert: String
    let kind: KeyKind

    init(_ label: String, insert: String? = nil, kind: KeyKind = .digit) {
        self.label = label
        self.insert = insert ?? label
        self.kind = kind
    }
}

struct CalculatorView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var expression = ""
    @State private var lastAnswer: Double = 0
    @State private var justEvaluated = false
    @State private var errorText: String?
    @AppStorage("angle") private var angleRaw = AngleMode.degrees.rawValue
    @AppStorage("history") private var historyData = Data()
    @State private var showScientific = false

    private var angle: AngleMode { AngleMode(rawValue: angleRaw) ?? .degrees }

    private var history: [HistoryItem] {
        (try? JSONDecoder().decode([HistoryItem].self, from: historyData)) ?? []
    }

    private let basicRows: [[Key]] = [
        [Key("AC", kind: .action), Key("⌫", kind: .action), Key("%", kind: .op), Key("÷", kind: .op)],
        [Key("7"), Key("8"), Key("9"), Key("×", kind: .op)],
        [Key("4"), Key("5"), Key("6"), Key("−", kind: .op)],
        [Key("1"), Key("2"), Key("3"), Key("+", kind: .op)],
        [Key("Ans", kind: .function), Key("0"), Key("."), Key("=", kind: .equals)],
    ]

    private let sciRows: [[Key]] = [
        [Key("sin", insert: "sin(", kind: .function), Key("cos", insert: "cos(", kind: .function),
         Key("tan", insert: "tan(", kind: .function), Key("(", kind: .function), Key(")", kind: .function)],
        [Key("sin⁻¹", insert: "asin(", kind: .function), Key("cos⁻¹", insert: "acos(", kind: .function),
         Key("tan⁻¹", insert: "atan(", kind: .function), Key("xʸ", insert: "^", kind: .function), Key("x²", insert: "^2", kind: .function)],
        [Key("ln", insert: "ln(", kind: .function), Key("log", insert: "log(", kind: .function),
         Key("√", insert: "√(", kind: .function), Key("π", kind: .function), Key("e", kind: .function)],
        [Key("x!", insert: "!", kind: .function), Key("1/x", insert: "^(-1)", kind: .function),
         Key("|x|", insert: "abs(", kind: .function), Key("eˣ", insert: "exp(", kind: .function), Key("EE", insert: "E", kind: .function)],
    ]

    private var preview: String {
        guard !expression.isEmpty, !justEvaluated,
              let v = try? ExpressionParser.evaluate(expression, angle: angle, ans: lastAnswer) else { return "" }
        return "= " + v.calcString
    }

    var body: some View {
        HStack(spacing: 0) {
            if sizeClass == .regular {
                historyPanel
                    .frame(width: 280)
                Divider()
            }
            VStack(spacing: 12) {
                display
                if sizeClass == .regular || showScientific {
                    keypad(sciRows, height: sizeClass == .regular ? 56 : 44)
                }
                keypad(basicRows, height: sizeClass == .regular ? 72 : 70)
            }
            .padding()
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var display: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack {
                Button(angle.rawValue) {
                    angleRaw = angle == .degrees ? AngleMode.radians.rawValue : AngleMode.degrees.rawValue
                }
                .font(.caption.bold())
                .buttonStyle(.bordered)
                if sizeClass != .regular {
                    Button {
                        withAnimation(.snappy) { showScientific.toggle() }
                    } label: {
                        Image(systemName: showScientific ? "function" : "x.squareroot")
                    }
                    .buttonStyle(.bordered)
                }
                Spacer()
            }
            Spacer(minLength: 0)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(expression.isEmpty ? "0" : expression)
                    .font(.system(size: 44, weight: .light, design: .rounded))
                    .lineLimit(1)
            }
            .defaultScrollAnchor(.trailing)
            Text(errorText ?? preview)
                .font(.title3)
                .foregroundStyle(errorText == nil ? Color.secondary : Color.red)
                .frame(height: 28)
        }
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .trailing)
        .foregroundStyle(.white)
    }

    private func keypad(_ rows: [[Key]], height: CGFloat) -> some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            press(key)
                        } label: {
                            Text(key.label)
                                .font(.system(size: key.kind == .function ? 18 : 28, weight: .medium, design: .rounded))
                                .frame(maxWidth: .infinity, minHeight: height)
                                .background(color(for: key), in: Capsule())
                                .foregroundStyle(key.kind == .action ? Color.black : Color.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func color(for key: Key) -> Color {
        switch key.kind {
        case .digit: Color(white: 0.2)
        case .op, .equals: .orange
        case .function: Color(white: 0.12)
        case .action: Color(white: 0.65)
        }
    }

    private var historyPanel: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("履歴").font(.headline)
                Spacer()
                Button("消去") { historyData = Data() }
                    .disabled(history.isEmpty)
            }
            .padding()
            List(Array(history.reversed())) { item in
                Button {
                    expression = item.expression
                    justEvaluated = false
                } label: {
                    VStack(alignment: .trailing) {
                        Text(item.expression).font(.caption).foregroundStyle(.secondary)
                        Text(item.result).font(.title3)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
        }
        .foregroundStyle(.white)
    }

    private func press(_ key: Key) {
        errorText = nil
        switch key.label {
        case "AC":
            expression = ""
            justEvaluated = false
        case "⌫":
            if justEvaluated {
                expression = ""
                justEvaluated = false
            } else if !expression.isEmpty {
                expression.removeLast()
            }
        case "=":
            evaluate()
        default:
            if justEvaluated {
                // 結果の続きから演算するか、新しい式を始める
                if key.kind == .op || key.insert.hasPrefix("^") || key.insert == "!" {
                    expression = "Ans"
                } else {
                    expression = ""
                }
                justEvaluated = false
            }
            expression += key.insert
        }
    }

    private func evaluate() {
        guard !expression.isEmpty else { return }
        do {
            let value = try ExpressionParser.evaluate(expression, angle: angle, ans: lastAnswer)
            var items = history
            items.append(HistoryItem(expression: expression, result: value.calcString))
            historyData = (try? JSONEncoder().encode(Array(items.suffix(100)))) ?? Data()
            lastAnswer = value
            expression = value.calcString
            justEvaluated = true
        } catch {
            errorText = "エラー"
        }
    }
}
