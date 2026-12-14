import SwiftUI
import AVFoundation

@main
struct PianoPadApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

enum Waveform: String, CaseIterable, Identifiable {
    case sine = "サイン", triangle = "三角", square = "矩形", saw = "ノコギリ", organ = "オルガン"
    var id: String { rawValue }

    func sample(_ p: Double) -> Double {
        switch self {
        case .sine: sin(2 * .pi * p)
        case .triangle: 4 * abs(p - 0.5) - 1
        case .square: p < 0.5 ? 0.6 : -0.6
        case .saw: (2 * p - 1) * 0.7
        case .organ: (sin(2 * .pi * p) + 0.5 * sin(4 * .pi * p) + 0.25 * sin(8 * .pi * p)) / 1.75
        }
    }
}

/// AVAudioSourceNode を使ったポリフォニックシンセ
final class Synth {
    private struct Voice {
        var note: Int
        var freq: Double
        var phase: Double = 0
        var amp: Double = 0
        var releasing = false
    }

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode!
    private let lock = NSLock()
    private var voices: [Voice] = []
    private var waveform: Waveform = .triangle
    private var releaseTime = 0.4

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let outputRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let sampleRate = outputRate > 0 ? outputRate : 44_100
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let attackStep = 1 / (sampleRate * 0.01)

        source = AVAudioSourceNode(format: format) { [unowned self] _, _, frameCount, bufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            self.lock.lock()
            let releaseStep = 1 / (sampleRate * max(self.releaseTime, 0.01))
            let wave = self.waveform
            for frame in 0..<Int(frameCount) {
                var value = 0.0
                for i in self.voices.indices {
                    if self.voices[i].releasing {
                        self.voices[i].amp = max(0, self.voices[i].amp - releaseStep)
                    } else if self.voices[i].amp < 1 {
                        self.voices[i].amp = min(1, self.voices[i].amp + attackStep)
                    }
                    value += wave.sample(self.voices[i].phase) * self.voices[i].amp
                    self.voices[i].phase += self.voices[i].freq / sampleRate
                    if self.voices[i].phase >= 1 { self.voices[i].phase -= 1 }
                }
                let out = Float(tanh(value * 0.35))
                for buffer in buffers {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = out
                }
            }
            self.voices.removeAll { $0.releasing && $0.amp <= 0 }
            self.lock.unlock()
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        try? engine.start()
    }

    func setWaveform(_ w: Waveform) {
        lock.lock(); waveform = w; lock.unlock()
    }

    func setRelease(_ t: Double) {
        lock.lock(); releaseTime = t; lock.unlock()
    }

    func noteOn(_ note: Int) {
        let freq = 440 * pow(2, Double(note - 69) / 12)
        lock.lock()
        voices.append(Voice(note: note, freq: freq))
        lock.unlock()
    }

    func noteOff(_ note: Int) {
        lock.lock()
        for i in voices.indices where voices[i].note == note && !voices[i].releasing {
            voices[i].releasing = true
        }
        lock.unlock()
    }

    func allOff() {
        lock.lock()
        for i in voices.indices { voices[i].releasing = true }
        lock.unlock()
    }
}

struct NoteEvent {
    let time: TimeInterval
    let note: Int
    let on: Bool
}

let noteNames = ["ド", "ド#", "レ", "レ#", "ミ", "ファ", "ファ#", "ソ", "ソ#", "ラ", "ラ#", "シ"]

struct ContentView: View {
    @State private var synth = Synth()
    @State private var baseNote = 60
    @State private var waveform: Waveform = .triangle
    @State private var release = 0.4
    @State private var showLabels = true
    @State private var recording = false
    @State private var recordStart = Date()
    @State private var events: [NoteEvent] = []
    @State private var playing = false
    @State private var playbackPressed: Set<Int> = []
    @State private var octaves = 2

    var body: some View {
        VStack(spacing: 12) {
            controls
                .padding(.horizontal)
            Keyboard(baseNote: baseNote, octaves: octaves, showLabels: showLabels, externallyPressed: playbackPressed,
                     onDown: down, onUp: up)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
        }
        .padding(.top)
        .onChange(of: waveform) { _, w in synth.setWaveform(w) }
        .onChange(of: release) { _, r in synth.setRelease(r) }
        .onAppear { synth.setWaveform(waveform) }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack {
                Text("PianoPad").font(.title2.bold())
                Spacer()
                Button {
                    if recording {
                        recording = false
                    } else {
                        events = []
                        recordStart = .now
                        recording = true
                    }
                } label: {
                    Label(recording ? "停止" : "録音", systemImage: recording ? "stop.circle.fill" : "record.circle")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.bordered)
                Button {
                    play()
                } label: {
                    Label("再生", systemImage: "play.fill")
                }
                .buttonStyle(.bordered)
                .disabled(events.isEmpty || recording || playing)
            }
            HStack {
                Picker("音色", selection: $waveform) {
                    ForEach(Waveform.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            HStack(spacing: 16) {
                Stepper("オクターブ: \(baseNote / 12 - 1)", value: $baseNote, in: 36...84, step: 12)
                    .fixedSize()
                Picker("鍵盤数", selection: $octaves) {
                    Text("1オクターブ").tag(1)
                    Text("2オクターブ").tag(2)
                    Text("3オクターブ").tag(3)
                }
                .fixedSize()
                VStack(alignment: .leading, spacing: 0) {
                    Text("余韻 \(release, specifier: "%.1f")秒").font(.caption)
                    Slider(value: $release, in: 0.05...2)
                }
                Toggle("音名", isOn: $showLabels).fixedSize()
            }
        }
    }

    private func down(_ note: Int) {
        synth.noteOn(note)
        if recording { events.append(NoteEvent(time: Date().timeIntervalSince(recordStart), note: note, on: true)) }
    }

    private func up(_ note: Int) {
        synth.noteOff(note)
        if recording { events.append(NoteEvent(time: Date().timeIntervalSince(recordStart), note: note, on: false)) }
    }

    private func play() {
        playing = true
        let list = events
        Task { @MainActor in
            let start = Date()
            for e in list {
                let wait = e.time - Date().timeIntervalSince(start)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if e.on {
                    synth.noteOn(e.note)
                    playbackPressed.insert(e.note)
                } else {
                    synth.noteOff(e.note)
                    playbackPressed.remove(e.note)
                }
            }
            synth.allOff()
            playbackPressed = []
            playing = false
        }
    }
}

struct Keyboard: View {
    let baseNote: Int
    let octaves: Int
    let showLabels: Bool
    let externallyPressed: Set<Int>
    let onDown: (Int) -> Void
    let onUp: (Int) -> Void

    private static let whiteOffsets = [0, 2, 4, 5, 7, 9, 11]

    private var whiteNotes: [Int] {
        var notes: [Int] = []
        for o in 0..<octaves {
            for w in Keyboard.whiteOffsets { notes.append(baseNote + o * 12 + w) }
        }
        notes.append(baseNote + octaves * 12)
        return notes
    }

    var body: some View {
        GeometryReader { geo in
            let whites = whiteNotes
            let whiteWidth = geo.size.width / CGFloat(whites.count)
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(whites, id: \.self) { note in
                        PianoKey(note: note, isBlack: false, showLabel: showLabels,
                                 externallyPressed: externallyPressed.contains(note), onDown: onDown, onUp: onUp)
                            .frame(width: whiteWidth, height: geo.size.height)
                    }
                }
                ForEach(Array(whites.enumerated()), id: \.offset) { index, note in
                    if [0, 2, 5, 7, 9].contains(note % 12), index < whites.count - 1 {
                        PianoKey(note: note + 1, isBlack: true, showLabel: showLabels,
                                 externallyPressed: externallyPressed.contains(note + 1), onDown: onDown, onUp: onUp)
                            .frame(width: whiteWidth * 0.62, height: geo.size.height * 0.6)
                            .offset(x: whiteWidth * (CGFloat(index) + 1) - whiteWidth * 0.31)
                    }
                }
            }
        }
    }
}

struct PianoKey: View {
    let note: Int
    let isBlack: Bool
    let showLabel: Bool
    let externallyPressed: Bool
    let onDown: (Int) -> Void
    let onUp: (Int) -> Void
    @State private var pressed = false

    var body: some View {
        let active = pressed || externallyPressed
        RoundedRectangle(cornerRadius: 6)
            .fill(isBlack
                  ? AnyShapeStyle(active ? Color.orange.gradient : Color.black.gradient)
                  : AnyShapeStyle(active ? Color.orange.opacity(0.6).gradient : Color.white.gradient))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.black.opacity(0.5), lineWidth: 1))
            .overlay(alignment: .bottom) {
                if showLabel {
                    Text(isBlack ? "" : noteNames[note % 12] + (note % 12 == 0 ? "\(note / 12 - 1)" : ""))
                        .font(.caption2.bold())
                        .foregroundStyle(.gray)
                        .padding(.bottom, 8)
                }
            }
            .scaleEffect(y: active ? 0.985 : 1, anchor: .top)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed {
                            pressed = true
                            onDown(note)
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        onUp(note)
                    }
            )
    }
}
