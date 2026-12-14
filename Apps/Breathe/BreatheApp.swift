import SwiftUI

@main
struct BreatheApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum BreathStep: Equatable {
    case inhale(Double)
    case hold(Double)
    case exhale(Double)
    case holdEmpty(Double)

    var duration: Double {
        switch self {
        case .inhale(let d), .hold(let d), .exhale(let d), .holdEmpty(let d): d
        }
    }

    var label: String {
        switch self {
        case .inhale: "吸って"
        case .hold: "止めて"
        case .exhale: "吐いて"
        case .holdEmpty: "止めて"
        }
    }

    /// 円の大きさ (0〜1)
    var targetScale: Double {
        switch self {
        case .inhale, .hold: 1
        case .exhale, .holdEmpty: 0.35
        }
    }
}

struct Technique: Identifiable, Hashable {
    let name: String
    let detail: String
    let steps: [BreathStep]
    let color: Color
    var id: String { name }

    static func == (a: Technique, b: Technique) -> Bool { a.name == b.name }
    func hash(into hasher: inout Hasher) { hasher.combine(name) }

    static let all: [Technique] = [
        Technique(name: "ボックス呼吸", detail: "4秒ずつ。集中力を高める", steps: [.inhale(4), .hold(4), .exhale(4), .holdEmpty(4)], color: .teal),
        Technique(name: "4-7-8 呼吸", detail: "寝る前のリラックスに", steps: [.inhale(4), .hold(7), .exhale(8)], color: .indigo),
        Technique(name: "深呼吸", detail: "5秒吸って5秒吐く", steps: [.inhale(5), .exhale(5)], color: .green),
        Technique(name: "リラックス呼吸", detail: "吐く息を長めに", steps: [.inhale(4), .exhale(6)], color: .blue),
        Technique(name: "エナジー呼吸", detail: "短く力強く目を覚ます", steps: [.inhale(2), .exhale(2)], color: .orange),
    ]
}

struct ContentView: View {
    @State private var technique = Technique.all[0]
    @State private var running = false
    @State private var stepIndex = 0
    @State private var scale = 0.35
    @State private var remaining = 0.0
    @State private var cycles = 0
    @State private var sessionMinutes = 3
    @State private var sessionStart: Date?
    @State private var finished = false

    private var currentStep: BreathStep { technique.steps[stepIndex % technique.steps.count] }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [technique.color.opacity(0.5), technique.color.opacity(0.1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 32) {
                    if !running {
                        Picker("テクニック", selection: $technique) {
                            ForEach(Technique.all) { Text($0.name).tag($0) }
                        }
                        .pickerStyle(.menu)
                        Text(technique.detail).foregroundStyle(.secondary)
                    }

                    ZStack {
                        ForEach(0..<6, id: \.self) { i in
                            Circle()
                                .fill(technique.color.opacity(0.25))
                                .frame(width: 140, height: 140)
                                .offset(x: 60 * scale)
                                .rotationEffect(.degrees(Double(i) * 60))
                        }
                        .scaleEffect(0.6 + scale * 0.9)
                        .rotationEffect(.degrees(scale * 90))
                        VStack {
                            Text(running ? currentStep.label : "準備OK")
                                .font(.title.bold())
                            if running {
                                Text("\(Int(remaining.rounded(.up)))")
                                    .font(.system(size: 44, weight: .light, design: .rounded))
                                    .monospacedDigit()
                                    .contentTransition(.numericText(countsDown: true))
                            }
                        }
                    }
                    .frame(width: 320, height: 320)

                    if running {
                        Text("\(cycles) サイクル").foregroundStyle(.secondary)
                    } else {
                        Stepper("時間: \(sessionMinutes)分", value: $sessionMinutes, in: 1...30)
                            .frame(maxWidth: 260)
                    }

                    Button {
                        running ? stop() : start()
                    } label: {
                        Text(running ? "終了" : "はじめる")
                            .font(.title3.bold())
                            .frame(width: 200)
                            .padding()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(technique.color)
                }
                .padding()
            }
            .navigationTitle("ブリーズ")
            .sensoryFeedback(.impact(weight: .medium), trigger: stepIndex)
            .task(id: running) {
                guard running else { return }
                await runSession()
            }
            .alert("おつかれさま 🌿", isPresented: $finished) {
                Button("OK") {}
            } message: {
                Text("\(cycles)サイクルの呼吸を行いました")
            }
        }
    }

    private func start() {
        stepIndex = 0
        cycles = 0
        sessionStart = .now
        running = true
        UIApplication.shared.isIdleTimerDisabled = true
    }

    private func stop() {
        running = false
        withAnimation(.easeInOut(duration: 1)) { scale = 0.35 }
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func runSession() async {
        while running && !Task.isCancelled {
            let step = currentStep
            withAnimation(.easeInOut(duration: step.duration)) { scale = step.targetScale }
            remaining = step.duration
            let end = Date().addingTimeInterval(step.duration)
            while Date() < end && running && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                withAnimation { remaining = max(0, end.timeIntervalSinceNow) }
            }
            guard running, !Task.isCancelled else { return }
            stepIndex += 1
            if stepIndex % technique.steps.count == 0 {
                cycles += 1
                if let s = sessionStart, Date().timeIntervalSince(s) >= Double(sessionMinutes * 60) {
                    stop()
                    finished = true
                    return
                }
            }
        }
    }
}
