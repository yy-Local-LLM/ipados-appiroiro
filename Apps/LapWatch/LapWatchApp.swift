import SwiftUI

@main
struct LapWatchApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

@Observable
final class Stopwatch {
    private(set) var isRunning = false
    private var startDate: Date?
    private var accumulated: TimeInterval = 0
    private(set) var laps: [TimeInterval] = [] // 各ラップの区間タイム
    private var lapStartTotal: TimeInterval = 0

    func elapsed(at date: Date = .now) -> TimeInterval {
        accumulated + (startDate.map { date.timeIntervalSince($0) } ?? 0)
    }

    func currentLap(at date: Date = .now) -> TimeInterval { elapsed(at: date) - lapStartTotal }

    func start() {
        startDate = .now
        isRunning = true
    }

    func stop() {
        accumulated = elapsed()
        startDate = nil
        isRunning = false
    }

    func lap() {
        let total = elapsed()
        laps.insert(total - lapStartTotal, at: 0)
        lapStartTotal = total
    }

    func reset() {
        stop()
        accumulated = 0
        lapStartTotal = 0
        laps = []
    }

    var best: TimeInterval? { laps.count > 1 ? laps.min() : nil }
    var worst: TimeInterval? { laps.count > 1 ? laps.max() : nil }
}

func formatTime(_ t: TimeInterval) -> String {
    let cs = Int((t * 100).rounded(.down))
    let h = cs / 360_000
    let m = (cs / 6000) % 60
    let s = (cs / 100) % 60
    let c = cs % 100
    return h > 0
        ? String(format: "%d:%02d:%02d.%02d", h, m, s, c)
        : String(format: "%02d:%02d.%02d", m, s, c)
}

struct ContentView: View {
    @State private var watch = Stopwatch()
    @State private var analog = false

    var body: some View {
        VStack(spacing: 24) {
            TimelineView(.animation(paused: !watch.isRunning)) { context in
                let elapsed = watch.elapsed(at: context.date)
                Group {
                    if analog {
                        AnalogDial(elapsed: elapsed)
                            .frame(maxWidth: 340, maxHeight: 340)
                    } else {
                        VStack {
                            Text(formatTime(elapsed))
                                .font(.system(size: 76, weight: .thin))
                                .monospacedDigit()
                                .minimumScaleFactor(0.4)
                                .lineLimit(1)
                            Text("ラップ " + formatTime(watch.currentLap(at: context.date)))
                                .font(.title3)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxHeight: 340)
                    }
                }
            }
            .padding(.top, 40)
            .onTapGesture { withAnimation { analog.toggle() } }

            HStack {
                Button {
                    watch.isRunning ? watch.lap() : watch.reset()
                } label: {
                    Text(watch.isRunning ? "ラップ" : "リセット")
                        .frame(width: 88, height: 88)
                        .background(Color(white: 0.2), in: Circle())
                }
                Spacer()
                Button {
                    watch.isRunning ? watch.stop() : watch.start()
                } label: {
                    Text(watch.isRunning ? "停止" : "開始")
                        .frame(width: 88, height: 88)
                        .foregroundStyle(watch.isRunning ? Color.red : Color.green)
                        .background((watch.isRunning ? Color.red : Color.green).opacity(0.25), in: Circle())
                }
                .sensoryFeedback(.impact, trigger: watch.isRunning)
            }
            .font(.title3)
            .buttonStyle(.plain)
            .padding(.horizontal, 32)

            List {
                ForEach(Array(watch.laps.enumerated()), id: \.offset) { index, lap in
                    HStack {
                        Text("ラップ \(watch.laps.count - index)")
                        Spacer()
                        Text(formatTime(lap)).monospacedDigit()
                    }
                    .foregroundStyle(lap == watch.best ? Color.green : lap == watch.worst ? Color.red : Color.primary)
                }
            }
            .listStyle(.plain)
        }
        .frame(maxWidth: 600)
    }
}

struct AnalogDial: View {
    let elapsed: TimeInterval

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0..<240 {
                let angle = Double(i) / 240 * 2 * .pi
                let major = i % 20 == 0
                let len: Double = major ? 14 : (i % 4 == 0 ? 8 : 4)
                var p = Path()
                p.move(to: CGPoint(x: center.x + (r - len) * sin(angle), y: center.y - (r - len) * cos(angle)))
                p.addLine(to: CGPoint(x: center.x + r * sin(angle), y: center.y - r * cos(angle)))
                ctx.stroke(p, with: .color(major ? .white : .gray), lineWidth: major ? 2 : 1)
                if major {
                    let num = i / 4 == 0 ? 60 : i / 4
                    let textPoint = CGPoint(x: center.x + (r - 34) * sin(angle), y: center.y - (r - 34) * cos(angle))
                    ctx.draw(Text("\(num)").font(.title3).foregroundStyle(.white), at: textPoint)
                }
            }
            // 秒針
            let secAngle = elapsed.truncatingRemainder(dividingBy: 60) / 60 * 2 * .pi
            var hand = Path()
            hand.move(to: CGPoint(x: center.x - (r * 0.15) * sin(secAngle), y: center.y + (r * 0.15) * cos(secAngle)))
            hand.addLine(to: CGPoint(x: center.x + (r - 8) * sin(secAngle), y: center.y - (r - 8) * cos(secAngle)))
            ctx.stroke(hand, with: .color(.orange), lineWidth: 2.5)
            // 分表示
            let minutes = Int(elapsed / 60)
            ctx.draw(Text(String(format: "%02d分", minutes)).font(.title2.monospacedDigit()).foregroundStyle(.orange),
                     at: CGPoint(x: center.x, y: center.y + r * 0.4))
            let dot = Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
            ctx.fill(dot, with: .color(.orange))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
