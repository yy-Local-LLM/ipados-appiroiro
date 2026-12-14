import SwiftUI

@main
struct BaseConverterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum Base: Int, CaseIterable, Identifiable {
    case bin = 2, oct = 8, dec = 10, hex = 16
    var id: Int { rawValue }
    var name: String {
        switch self {
        case .bin: "2進数"
        case .oct: "8進数"
        case .dec: "10進数"
        case .hex: "16進数"
        }
    }
    var prefix: String {
        switch self {
        case .bin: "0b"
        case .oct: "0o"
        case .dec: ""
        case .hex: "0x"
        }
    }
}

enum BitWidth: Int, CaseIterable, Identifiable {
    case b8 = 8, b16 = 16, b32 = 32, b64 = 64
    var id: Int { rawValue }
}

struct ContentView: View {
    @State private var value: UInt64 = 2026
    @State private var input = "2026"
    @State private var inputBase: Base = .dec
    @State private var width: BitWidth = .b32
    @State private var signed = false
    @State private var asciiInput = ""

    private var mask: UInt64 { width == .b64 ? .max : (1 << UInt64(width.rawValue)) - 1 }
    private var masked: UInt64 { value & mask }

    private var signedValue: Int64 {
        let bits = width.rawValue
        if bits == 64 { return Int64(bitPattern: masked) }
        let signBit: UInt64 = 1 << UInt64(bits - 1)
        return masked & signBit != 0 ? Int64(masked) - Int64(1 << UInt64(bits)) : Int64(masked)
    }

    private func text(for base: Base) -> String {
        if base == .dec && signed { return String(signedValue) }
        let raw = String(masked, radix: base.rawValue).uppercased()
        if base == .bin {
            let padded = String(repeating: "0", count: max(0, width.rawValue - raw.count)) + raw
            return stride(from: 0, to: padded.count, by: 4).map { i in
                let start = padded.index(padded.startIndex, offsetBy: i)
                let end = padded.index(start, offsetBy: 4, limitedBy: padded.endIndex) ?? padded.endIndex
                return String(padded[start..<end])
            }.joined(separator: " ")
        }
        return raw
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("入力") {
                    Picker("入力の基数", selection: $inputBase) {
                        ForEach(Base.allCases) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("値", text: $input)
                        .font(.system(.title2, design: .monospaced))
                        .keyboardType(inputBase == .hex ? .asciiCapable : .numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                        .onChange(of: input) { _, _ in parseInput() }
                        .onChange(of: inputBase) { _, _ in input = text(for: inputBase).replacingOccurrences(of: " ", with: "") }
                    Picker("ビット幅", selection: $width) {
                        ForEach(BitWidth.allCases) { Text("\($0.rawValue)bit").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("符号付き (2の補数)", isOn: $signed)
                }

                Section("変換結果") {
                    ForEach(Base.allCases) { base in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(base.name).font(.caption).foregroundStyle(.secondary)
                            Text(base.prefix + text(for: base))
                                .font(.system(.body, design: .monospaced).bold())
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .minimumScaleFactor(0.5)
                        }
                        .contextMenu {
                            Button("コピー", systemImage: "doc.on.doc") {
                                UIPasteboard.general.string = text(for: base).replacingOccurrences(of: " ", with: "")
                            }
                        }
                    }
                }

                Section {
                    BitGrid(value: $value, width: width.rawValue)
                } header: {
                    Text("ビット (タップで反転)")
                }

                Section("ビット演算") {
                    HStack {
                        opButton("NOT") { value = ~value & mask }
                        opButton("<< 1") { value = (value << 1) & mask }
                        opButton(">> 1") { value = value >> 1 }
                        opButton("+1") { value = (value &+ 1) & mask }
                        opButton("-1") { value = (value &- 1) & mask }
                    }
                    LabeledContent("立っているビット数", value: "\(masked.nonzeroBitCount)")
                    if masked < 0x110000, let scalar = Unicode.Scalar(UInt32(masked)), masked >= 0x20 {
                        LabeledContent("文字", value: String(Character(scalar)))
                    }
                }

                Section("文字 → コード") {
                    TextField("文字を入力 (例: A あ 😀)", text: $asciiInput)
                    ForEach(Array(asciiInput.unicodeScalars.prefix(20).enumerated()), id: \.offset) { _, s in
                        HStack {
                            Text(String(Character(s))).frame(width: 30)
                            Text("U+" + String(s.value, radix: 16, uppercase: true))
                                .font(.caption.monospaced())
                            Spacer()
                            Text("UTF-8: " + String(Character(s)).utf8.map { String(format: "%02X", $0) }.joined(separator: " "))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        .onTapGesture { value = UInt64(s.value); syncInput() }
                    }
                }
            }
            .navigationTitle("進数変換")
            .onChange(of: value) { _, _ in syncInput() }
        }
    }

    private func opButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.caption.monospaced().bold())
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
    }

    private func parseInput() {
        var s = input.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "_", with: "")
        for p in ["0x", "0X", "0b", "0B", "0o", "0O"] where s.hasPrefix(p) { s.removeFirst(2) }
        if s.isEmpty { return }
        if inputBase == .dec, s.hasPrefix("-"), let v = Int64(s) {
            value = UInt64(bitPattern: v) & mask
        } else if let v = UInt64(s, radix: inputBase.rawValue) {
            value = v & mask
        }
    }

    private func syncInput() {
        let t = text(for: inputBase).replacingOccurrences(of: " ", with: "")
        let current = input.replacingOccurrences(of: " ", with: "").uppercased()
        if t.uppercased() != current { input = t }
    }
}

struct BitGrid: View {
    @Binding var value: UInt64
    let width: Int

    var body: some View {
        let columns = min(width, 16)
        VStack(spacing: 6) {
            ForEach(0..<(width / columns), id: \.self) { row in
                HStack(spacing: 3) {
                    ForEach(0..<columns, id: \.self) { col in
                        let bit = width - 1 - (row * columns + col)
                        let on = (value >> UInt64(bit)) & 1 == 1
                        VStack(spacing: 1) {
                            Text(on ? "1" : "0")
                                .font(.system(.callout, design: .monospaced).bold())
                                .frame(maxWidth: .infinity, minHeight: 28)
                                .background(on ? Color.accentColor : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 4))
                                .foregroundStyle(on ? Color.white : Color.primary)
                            Text("\(bit)").font(.system(size: 7)).foregroundStyle(.secondary)
                        }
                        .onTapGesture { value ^= (1 << UInt64(bit)) }
                        if col % 4 == 3 && col != columns - 1 { Spacer().frame(width: 4) }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}
