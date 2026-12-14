import SwiftUI
import AVFoundation

@main
struct MetronomeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

@Observable
final class MetronomeEngine {
    var bpm: Double = 120
    var beatsPerBar = 4
    var subdivision = 1 // 1=4分, 2=8分, 3=3連, 4=16分
    private(set) var isPlaying = false
    private(set) var startTime: Date?

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    }

    private func makeBarBuffer() -> AVAudioPCMBuffer {
        let sampleRate = format.sampleRate
        let framesPerTick = Int(sampleRate * 60 / bpm / Double(subdivision))
        let ticks = beatsPerBar * subdivision
        let total = AVAudioFrameCount(framesPerTick * ticks)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: total)!
        buffer.frameLength = total
        let data = buffer.floatChannelData![0]
        for i in 0..<Int(total) { data[i] = 0 }

        for tick in 0..<ticks {
            let isAccent = tick == 0
            let isBeat = tick % subdivision == 0
            let freq: Double = isAccent ? 1760 : (isBeat ? 1100 : 800)
            let gain: Double = isAccent ? 0.9 : (isBeat ? 0.6 : 0.3)
            let clickLength = min(Int(sampleRate * 0.04), framesPerTick)
            let start = tick * framesPerTick
            for i in 0..<clickLength {
                let t = Double(i) / sampleRate
                let envelope = exp(-t * 90)
                data[start + i] = Float(sin(2 * .pi * freq * t) * envelope * gain)
            }
        }
        return buffer
    }

    func start() {
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            if !engine.isRunning { try engine.start() }
        } catch {
            return
        }
        player.stop()
        player.scheduleBuffer(makeBarBuffer(), at: nil, options: .loops)
        player.play()
        startTime = .now
        isPlaying = true
    }

    func stop() {
        player.stop()
        isPlaying = false
        startTime = nil
    }

    func restartIfPlaying() {
        if isPlaying { start() }
    }

    /// 現在の拍 (0始まり)
    func beatIndex(at date: Date) -> Int {
        guard let startTime else { return -1 }
        let beats = date.timeIntervalSince(startTime) * bpm / 60
        return Int(beats) % beatsPerBar
    }
}

struct ContentView: View {
    @State private var metro = MetronomeEngine()
    @State private var tapTimes: [Date] = []

    private var tempoName: String {
        switch metro.bpm {
        case ..<60: "Largo"
        case ..<76: "Adagio"
        case ..<108: "Andante"
        case ..<120: "Moderato"
        case ..<156: "Allegro"
        case ..<176: "Vivace"
        default: "Presto"
        }
    }

    var body: some View {
        VStack(spacing: 28) {
            TimelineView(.animation(paused: !metro.isPlaying)) { ctx in
                let beat = metro.beatIndex(at: ctx.date)
                HStack(spacing: 14) {
                    ForEach(0..<metro.beatsPerBar, id: \.self) { i in
                        Circle()
                            .fill(i == beat ? (i == 0 ? Color.orange : Color.green) : Color.white.opacity(0.15))
                            .frame(width: 34, height: 34)
                            .scaleEffect(i == beat ? 1.25 : 1)
                    }
                }
                .animation(.easeOut(duration: 0.08), value: beat)
            }
            .frame(height: 50)

            VStack(spacing: 0) {
                Text("\(Int(metro.bpm))")
                    .font(.system(size: 120, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("BPM ・ \(tempoName)")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 20) {
                stepButton("-5") { changeBPM(-5) }
                stepButton("-1") { changeBPM(-1) }
                stepButton("+1") { changeBPM(1) }
                stepButton("+5") { changeBPM(5) }
            }

            Slider(value: $metro.bpm, in: 30...260, step: 1, onEditingChanged: { editing in
                if !editing { metro.restartIfPlaying() }
            })
            .tint(.orange)
            .padding(.horizontal)

            HStack {
                Picker("拍子", selection: $metro.beatsPerBar) {
                    ForEach(1...12, id: \.self) { Text("\($0)/4").tag($0) }
                }
                Picker("細分", selection: $metro.subdivision) {
                    Text("♩").tag(1)
                    Text("♫").tag(2)
                    Text("3連").tag(3)
                    Text("16分").tag(4)
                }
                .pickerStyle(.segmented)
            }
            .padding(.horizontal)
            .onChange(of: metro.beatsPerBar) { _, _ in metro.restartIfPlaying() }
            .onChange(of: metro.subdivision) { _, _ in metro.restartIfPlaying() }

            HStack(spacing: 24) {
                Button("タップ") { tap() }
                    .font(.title3.bold())
                    .frame(width: 110, height: 110)
                    .background(Color.white.opacity(0.1), in: Circle())
                Button {
                    metro.isPlaying ? metro.stop() : metro.start()
                } label: {
                    Image(systemName: metro.isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 44))
                        .frame(width: 110, height: 110)
                        .background(Color.orange, in: Circle())
                        .foregroundStyle(.black)
                }
            }
            .buttonStyle(.plain)
        }
        .padding()
        .frame(maxWidth: 600)
    }

    private func stepButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(label, action: action)
            .font(.headline.monospacedDigit())
            .frame(width: 60, height: 44)
            .background(Color.white.opacity(0.1), in: Capsule())
            .buttonStyle(.plain)
    }

    private func changeBPM(_ delta: Double) {
        withAnimation { metro.bpm = min(max(metro.bpm + delta, 30), 260) }
        metro.restartIfPlaying()
    }

    private func tap() {
        let now = Date()
        tapTimes = tapTimes.filter { now.timeIntervalSince($0) < 3 } + [now]
        guard tapTimes.count >= 2 else { return }
        let intervals = zip(tapTimes.dropFirst(), tapTimes).map { $0.timeIntervalSince($1) }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        withAnimation { metro.bpm = min(max((60 / avg).rounded(), 30), 260) }
        metro.restartIfPlaying()
    }
}
