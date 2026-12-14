import SwiftUI
import AVFoundation

@main
struct MorseApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum MorseCode {
    static let table: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.", "H": "....",
        "I": "..", "J": ".---", "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---", "P": ".--.",
        "Q": "--.-", "R": ".-.", "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....",
        "6": "-....", "7": "--...", "8": "---..", "9": "----.",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", "'": ".----.", "!": "-.-.--", "/": "-..-.",
        "(": "-.--.", ")": "-.--.-", "&": ".-...", ":": "---...", ";": "-.-.-.", "=": "-...-",
        "+": ".-.-.", "-": "-....-", "_": "..--.-", "\"": ".-..-.", "@": ".--.-.",
    ]

    static let reverse: [String: Character] = Dictionary(uniqueKeysWithValues: table.map { ($1, $0) })

    /// 文字間は空白1つ、単語間は " / "
    static func encode(_ text: String) -> String {
        text.uppercased()
            .split(separator: " ", omittingEmptySubsequences: true)
            .map { word in word.compactMap { table[$0] }.joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    static func decode(_ code: String) -> String {
        let normalized = code
            .replacingOccurrences(of: "・", with: ".")
            .replacingOccurrences(of: "ー", with: "-")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "_", with: "-")
        return normalized
            .components(separatedBy: "/")
            .map { word in
                word.split(separator: " ").map { reverse[String($0)].map(String.init) ?? "?" }.joined()
            }
            .joined(separator: " ")
    }
}

/// サイン波でトーンを鳴らすシンプルなシンセ
final class TonePlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? engine.start()
    }

    func play(code: String, unit: Double, frequency: Double) -> Double {
        var segments: [(on: Bool, units: Int)] = []
        for ch in code {
            switch ch {
            case ".": segments += [(true, 1), (false, 1)]
            case "-": segments += [(true, 3), (false, 1)]
            case " ": segments.append((false, 2))   // 文字間 = 3 (直前の1と合わせて)
            case "/": segments.append((false, 2))   // 単語間 = 7 (前後の空白と合わせて)
            default: break
            }
        }
        let sr = format.sampleRate
        let totalUnits = segments.reduce(0) { $0 + $1.units }
        let frames = AVAudioFrameCount(Double(totalUnits) * unit * sr)
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return 0 }
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        var pos = 0
        for seg in segments {
            let n = Int(Double(seg.units) * unit * sr)
            for i in 0..<n where pos + i < Int(frames) {
                if seg.on {
                    let fade = min(1, Double(min(i, n - i)) / (sr * 0.005)) // クリックノイズ防止
                    data[pos + i] = Float(sin(2 * .pi * frequency * Double(i) / sr) * 0.5 * fade)
                } else {
                    data[pos + i] = 0
                }
            }
            pos += n
        }
        if !engine.isRunning { try? engine.start() }
        player.stop()
        player.scheduleBuffer(buffer, at: nil)
        player.play()
        return Double(totalUnits) * unit
    }

    func stop() { player.stop() }
}

struct ContentView: View {
    @State private var input = "SOS HELLO"
    @State private var codeInput = ""
    @State private var wpm = 15.0
    @State private var frequency = 700.0
    @State private var flash = false
    @State private var useTorch = false
    @State private var playing = false
    @State private var player = TonePlayer()
    @State private var playTask: Task<Void, Never>?
    @State private var tapCode = ""
    @State private var pressStart: Date?

    private var unit: Double { 1.2 / wpm }
    private var encoded: String { MorseCode.encode(input) }

    var body: some View {
        NavigationStack {
            Form {
                Section("テキスト → モールス") {
                    TextField("英数字を入力", text: $input)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Text(encoded.isEmpty ? "-" : encoded)
                        .font(.system(.title3, design: .monospaced).bold())
                        .textSelection(.enabled)
                    HStack {
                        Button {
                            playing ? stopPlayback() : startPlayback(encoded)
                        } label: {
                            Label(playing ? "停止" : "再生", systemImage: playing ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                        Toggle("ライト", isOn: $useTorch).fixedSize()
                    }
                }

                Section("モールス → テキスト") {
                    TextField(".... . .-.. .-.. --- / .-- --- .-. .-.. -..", text: $codeInput)
                        .font(.body.monospaced())
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Text(MorseCode.decode(codeInput)).font(.title3.bold())
                }

                Section {
                    VStack(spacing: 12) {
                        Text(tapCode.isEmpty ? "下のキーを長押し/タップ" : tapCode)
                            .font(.system(.title2, design: .monospaced))
                        Text(MorseCode.decode(tapCode)).font(.title.bold())
                        Circle()
                            .fill(pressStart == nil ? Color.accentColor : Color.orange)
                            .frame(width: 110, height: 110)
                            .overlay(Text("KEY").font(.headline).foregroundStyle(.white))
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { _ in if pressStart == nil { pressStart = .now } }
                                    .onEnded { _ in
                                        guard let s = pressStart else { return }
                                        tapCode += Date().timeIntervalSince(s) < unit * 2 ? "." : "-"
                                        pressStart = nil
                                    }
                            )
                        HStack {
                            Button("文字区切り") { tapCode += " " }
                            Button("単語区切り") { tapCode += " / " }
                            Button("消去", role: .destructive) { tapCode = "" }
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity)
                } header: {
                    Text("電鍵モード")
                }

                Section("設定") {
                    VStack(alignment: .leading) {
                        Text("速度: \(Int(wpm)) WPM")
                        Slider(value: $wpm, in: 5...40, step: 1)
                    }
                    VStack(alignment: .leading) {
                        Text("音の高さ: \(Int(frequency)) Hz")
                        Slider(value: $frequency, in: 300...1200, step: 10)
                    }
                }

                Section("早見表") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], alignment: .leading) {
                        ForEach(MorseCode.table.keys.sorted(), id: \.self) { k in
                            HStack {
                                Text(String(k)).bold().frame(width: 18)
                                Text(MorseCode.table[k] ?? "").font(.caption.monospaced())
                            }
                        }
                    }
                }
            }
            .navigationTitle("モールス信号")
            .overlay {
                if flash {
                    Color.white.ignoresSafeArea().allowsHitTesting(false)
                }
            }
        }
    }

    private func startPlayback(_ code: String) {
        guard !code.isEmpty else { return }
        playing = true
        _ = player.play(code: code, unit: unit, frequency: frequency)
        playTask = Task { @MainActor in
            for ch in code {
                if Task.isCancelled { break }
                switch ch {
                case ".", "-":
                    setLight(true)
                    try? await Task.sleep(for: .seconds(unit * (ch == "." ? 1 : 3)))
                    setLight(false)
                    try? await Task.sleep(for: .seconds(unit))
                default:
                    try? await Task.sleep(for: .seconds(unit * 2))
                }
            }
            setLight(false)
            playing = false
        }
    }

    private func stopPlayback() {
        playTask?.cancel()
        player.stop()
        setLight(false)
        playing = false
    }

    private func setLight(_ on: Bool) {
        flash = on && !useTorch
        guard useTorch, let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }
}
