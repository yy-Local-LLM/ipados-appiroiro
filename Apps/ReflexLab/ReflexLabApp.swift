import SwiftUI

@main
struct ReflexLabApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}

struct HomeView: View {
    @AppStorage("bestReaction") private var bestReaction = 0.0
    @AppStorage("bestTaps") private var bestTaps = 0
    @AppStorage("bestSchulte") private var bestSchulte = 0.0

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    ReactionGame(best: $bestReaction)
                } label: {
                    row("反応速度", "緑になった瞬間にタップ", "bolt.fill", .green,
                        best: bestReaction > 0 ? "\(Int(bestReaction * 1000)) ms" : "-")
                }
                NavigationLink {
                    TapRush(best: $bestTaps)
                } label: {
                    row("10秒連打", "10秒で何回タップできる？", "hand.tap.fill", .orange,
                        best: bestTaps > 0 ? "\(bestTaps) 回" : "-")
                }
                NavigationLink {
                    NumberHunt(best: $bestSchulte)
                } label: {
                    row("数字さがし", "1から25まで順番にタップ", "number.square.fill", .blue,
                        best: bestSchulte > 0 ? String(format: "%.2f 秒", bestSchulte) : "-")
                }
                NavigationLink {
                    ColorWordGame()
                } label: {
                    row("色と文字", "文字の“色”を答えよう", "paintpalette.fill", .purple, best: "")
                }
            }
            .navigationTitle("反射神経ラボ")
        }
    }

    private func row(_ title: String, _ sub: String, _ icon: String, _ color: Color, best: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(sub).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !best.isEmpty {
                VStack(alignment: .trailing) {
                    Text("ベスト").font(.caption2).foregroundStyle(.secondary)
                    Text(best).font(.subheadline.bold().monospacedDigit())
                }
            }
        }
        .padding(.vertical, 6)
    }
}

// MARK: - 反応速度

struct ReactionGame: View {
    enum Phase { case idle, waiting, go, result(Double), early }

    @Binding var best: Double
    @State private var phase: Phase = .idle
    @State private var goDate = Date()
    @State private var results: [Double] = []
    @State private var waitTask: Task<Void, Never>?

    private var background: Color {
        switch phase {
        case .idle, .result: .blue
        case .waiting: .red
        case .go: .green
        case .early: .orange
        }
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            VStack(spacing: 16) {
                switch phase {
                case .idle:
                    Image(systemName: "bolt.fill").font(.system(size: 70))
                    Text("タップでスタート").font(.largeTitle.bold())
                    Text("画面が緑になったらすぐタップ！")
                case .waiting:
                    Text("待って…").font(.system(size: 54, weight: .bold))
                case .go:
                    Text("タップ！").font(.system(size: 64, weight: .heavy))
                case .result(let t):
                    Text("\(Int(t * 1000)) ms").font(.system(size: 72, weight: .heavy, design: .rounded))
                    Text(rating(t)).font(.title2)
                    if !results.isEmpty {
                        Text("平均 \(Int(results.reduce(0, +) / Double(results.count) * 1000)) ms (\(results.count)回)")
                    }
                    Text("タップでもう一度").padding(.top)
                case .early:
                    Text("フライング！").font(.system(size: 54, weight: .heavy))
                    Text("タップでやり直し")
                }
            }
            .foregroundStyle(.white)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: tap)
        .navigationTitle("反応速度")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { waitTask?.cancel() }
    }

    private func rating(_ t: Double) -> String {
        switch t {
        case ..<0.18: "⚡️ 超人的！"
        case ..<0.23: "🚀 すごく速い"
        case ..<0.28: "👍 平均より速い"
        case ..<0.35: "🙂 ふつう"
        default: "🐢 もう少し！"
        }
    }

    private func tap() {
        switch phase {
        case .idle, .result, .early:
            phase = .waiting
            waitTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(Double.random(in: 1.5...4.5)))
                guard !Task.isCancelled else { return }
                goDate = .now
                phase = .go
            }
        case .waiting:
            waitTask?.cancel()
            phase = .early
        case .go:
            let t = Date().timeIntervalSince(goDate)
            results.append(t)
            if best == 0 || t < best { best = t }
            phase = .result(t)
        }
    }
}

// MARK: - 連打

struct TapRush: View {
    @Binding var best: Int
    @State private var taps = 0
    @State private var endDate: Date?
    @State private var finished = false
    @State private var ripples: [UUID] = []

    var body: some View {
        VStack(spacing: 20) {
            TimelineView(.periodic(from: .now, by: 0.05)) { ctx in
                let left = endDate.map { max(0, $0.timeIntervalSince(ctx.date)) } ?? 10
                Text(String(format: "%.2f", left))
                    .font(.system(size: 40, weight: .bold, design: .monospaced))
                    .foregroundStyle(left < 3 ? Color.red : Color.primary)
                    .onChange(of: left == 0) { _, done in
                        if done && endDate != nil && !finished {
                            finished = true
                            if taps > best { best = taps }
                        }
                    }
            }
            Text("\(taps)")
                .font(.system(size: 100, weight: .heavy, design: .rounded))
                .contentTransition(.numericText(value: Double(taps)))
            ZStack {
                Circle()
                    .fill(finished ? Color.gray.gradient : Color.orange.gradient)
                    .frame(width: 240, height: 240)
                    .overlay(Text(finished ? "終了！" : endDate == nil ? "タップで開始" : "連打！").font(.title.bold()).foregroundStyle(.white))
                ForEach(ripples, id: \.self) { _ in
                    Circle().stroke(Color.orange, lineWidth: 3)
                        .frame(width: 240, height: 240)
                        .transition(.asymmetric(insertion: .identity, removal: .scale(scale: 1.4).combined(with: .opacity)))
                }
            }
            .onTapGesture {
                guard !finished else { return }
                if endDate == nil { endDate = Date().addingTimeInterval(10) }
                taps += 1
                let id = UUID()
                ripples.append(id)
                withAnimation(.easeOut(duration: 0.4)) { ripples.removeAll { $0 == id } }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
            if finished {
                Text("1秒あたり \(String(format: "%.1f", Double(taps) / 10)) 回").font(.title3)
                Button("もう一度") {
                    taps = 0
                    endDate = nil
                    finished = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .navigationTitle("10秒連打")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 数字さがし (シュルテ表)

struct NumberHunt: View {
    @Binding var best: Double
    @State private var numbers = Array(1...25).shuffled()
    @State private var next = 1
    @State private var start: Date?
    @State private var finishTime: Double?
    @State private var wrong: Int?

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text("次: \(min(next, 25))").font(.title2.bold())
                Spacer()
                TimelineView(.periodic(from: .now, by: 0.05)) { ctx in
                    let t = finishTime ?? start.map { ctx.date.timeIntervalSince($0) } ?? 0
                    Text(String(format: "%.2f 秒", t)).font(.title2.monospacedDigit())
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(numbers, id: \.self) { n in
                    Button {
                        tap(n)
                    } label: {
                        Text("\(n)")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .aspectRatio(1, contentMode: .fit)
                            .background(n < next ? Color.green.opacity(0.25) : wrong == n ? Color.red.opacity(0.4) : Color.blue.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(n < next ? Color.secondary : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            if let finishTime {
                Text("🎉 \(String(format: "%.2f", finishTime)) 秒！").font(.largeTitle.bold())
                Button("もう一度") { reset() }.buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(maxWidth: 600)
        .navigationTitle("数字さがし")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("リセット") { reset() } }
    }

    private func tap(_ n: Int) {
        guard finishTime == nil else { return }
        if start == nil { start = .now }
        if n == next {
            next += 1
            wrong = nil
            if next > 25, let start {
                let t = Date().timeIntervalSince(start)
                finishTime = t
                if best == 0 || t < best { best = t }
            }
        } else if n >= next {
            withAnimation { wrong = n }
        }
    }

    private func reset() {
        numbers = Array(1...25).shuffled()
        next = 1
        start = nil
        finishTime = nil
        wrong = nil
    }
}

// MARK: - 色と文字 (ストループ)

struct ColorWordGame: View {
    private let palette: [(String, Color)] = [("あか", .red), ("あお", .blue), ("みどり", .green), ("きいろ", .yellow), ("むらさき", .purple)]
    @State private var word = 0
    @State private var ink = 1
    @State private var score = 0
    @State private var miss = 0
    @State private var endDate: Date?
    @State private var over = false

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Text("正解 \(score)").font(.headline)
                Spacer()
                Text("ミス \(miss)").font(.headline).foregroundStyle(.red)
                Spacer()
                TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                    let left = endDate.map { max(0, $0.timeIntervalSince(ctx.date)) } ?? 30
                    Text(String(format: "%.1f", left)).monospacedDigit()
                        .onChange(of: left == 0) { _, done in if done && endDate != nil { over = true } }
                }
            }
            Spacer()
            Text("文字の「色」はどれ？").foregroundStyle(.secondary)
            Text(palette[word].0)
                .font(.system(size: 80, weight: .heavy))
                .foregroundStyle(palette[ink].1)
            Spacer()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 12) {
                ForEach(palette.indices, id: \.self) { i in
                    Button(palette[i].0) { answer(i) }
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        .buttonStyle(.plain)
                        .disabled(over)
                }
            }
            if over {
                Text("終了！ 正解 \(score) ・ ミス \(miss)").font(.title2.bold())
                Button("もう一度") {
                    score = 0
                    miss = 0
                    endDate = nil
                    over = false
                    shuffle()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(maxWidth: 600)
        .navigationTitle("色と文字 (30秒)")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.error, trigger: miss)
        .onAppear(perform: shuffle)
    }

    private func answer(_ i: Int) {
        if endDate == nil { endDate = Date().addingTimeInterval(30) }
        if i == ink { score += 1 } else { miss += 1 }
        shuffle()
    }

    private func shuffle() {
        word = Int.random(in: 0..<palette.count)
        repeat { ink = Int.random(in: 0..<palette.count) } while ink == word && Bool.random()
    }
}
