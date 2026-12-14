import SwiftUI

@main
struct QuizJapanApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}

struct HomeView: View {
    @AppStorage("bestScores") private var bestData = Data()
    @State private var count = 10
    @State private var onlyTricky = false
    @State private var timed = true
    @State private var playing: QuizMode?

    private var bests: [String: Int] { (try? JSONDecoder().decode([String: Int].self, from: bestData)) ?? [:] }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(QuizMode.allCases) { mode in
                        Button {
                            playing = mode
                        } label: {
                            HStack {
                                Image(systemName: mode.icon)
                                    .font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading) {
                                    Text(mode.rawValue).font(.headline)
                                    Text("ベスト: \(bests[mode.rawValue].map { "\($0)点" } ?? "-")")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "play.circle.fill").font(.title2)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("クイズを選ぶ")
                }
                Section("設定") {
                    Picker("問題数", selection: $count) {
                        ForEach([5, 10, 20, 47], id: \.self) { Text("\($0)問").tag($0) }
                    }
                    Toggle("1問10秒の制限時間", isOn: $timed)
                    Toggle("県名と違う県庁所在地だけ出題", isOn: $onlyTricky)
                }
            }
            .navigationTitle("ご当地クイズ")
            .fullScreenCover(item: $playing) { mode in
                QuizView(mode: mode, questions: QuizFactory.make(mode: mode, count: count, onlyTricky: onlyTricky), timed: timed) { score in
                    var b = bests
                    if score > (b[mode.rawValue] ?? 0) {
                        b[mode.rawValue] = score
                        bestData = (try? JSONEncoder().encode(b)) ?? Data()
                    }
                }
            }
        }
    }
}

struct AnswerRecord: Identifiable {
    let id = UUID()
    let question: Question
    let chosen: String?
    var correct: Bool { chosen == question.answer }
}

struct QuizView: View {
    let mode: QuizMode
    let questions: [Question]
    let timed: Bool
    let onFinish: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    @State private var chosen: String?
    @State private var records: [AnswerRecord] = []
    @State private var score = 0
    @State private var deadline = Date().addingTimeInterval(10)
    @State private var streak = 0

    private var finished: Bool { index >= questions.count }

    var body: some View {
        NavigationStack {
            Group {
                if finished {
                    resultView
                } else {
                    questionView(questions[index])
                }
            }
            .padding()
            .frame(maxWidth: 700)
            .navigationTitle(mode.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("やめる") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Text("\(score)点").font(.headline.monospacedDigit()) }
            }
        }
    }

    private func questionView(_ q: Question) -> some View {
        VStack(spacing: 20) {
            HStack {
                Text("第\(index + 1)問 / \(questions.count)").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                if streak >= 3 { Text("🔥 \(streak)連続正解").font(.subheadline.bold()).foregroundStyle(.orange) }
            }
            ProgressView(value: Double(index), total: Double(questions.count))
            if timed {
                TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
                    let left = max(0, deadline.timeIntervalSince(ctx.date))
                    ProgressView(value: left, total: 10)
                        .tint(left < 3 ? .red : .green)
                        .onChange(of: left == 0) { _, timeout in
                            if timeout && chosen == nil { choose(nil) }
                        }
                }
            }
            Spacer()
            if let big = q.big {
                Text(big).font(.system(size: 120))
            }
            Text(q.prompt)
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Spacer()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(q.choices, id: \.self) { c in
                    Button {
                        choose(c)
                    } label: {
                        Text(c)
                            .font(.title3.bold())
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .background(background(for: c, q), in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(chosen != nil && (c == q.answer || c == chosen) ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .disabled(chosen != nil)
                }
            }
            if chosen != nil {
                Text(chosen == q.answer ? "⭕️ 正解！" : "❌ 正解は「\(q.answer)」")
                    .font(.title2.bold())
                    .foregroundStyle(chosen == q.answer ? Color.green : Color.red)
                    .transition(.scale)
            }
        }
        .sensoryFeedback(trigger: chosen) { _, new in
            guard let new else { return nil }
            return new == q.answer ? .success : .error
        }
    }

    private func background(for choice: String, _ q: Question) -> Color {
        guard let chosen else { return Color(.secondarySystemBackground) }
        if choice == q.answer { return .green }
        if choice == chosen { return .red }
        return Color(.secondarySystemBackground)
    }

    private func choose(_ c: String?) {
        guard !finished, chosen == nil else { return }
        let q = questions[index]
        withAnimation { chosen = c ?? "" }
        records.append(AnswerRecord(question: q, chosen: c))
        if c == q.answer {
            streak += 1
            let timeBonus = timed ? Int(max(0, deadline.timeIntervalSinceNow)) : 0
            score += 10 + timeBonus + min(streak, 5)
        } else {
            streak = 0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation {
                chosen = nil
                index += 1
                deadline = Date().addingTimeInterval(10)
            }
            if index >= questions.count { onFinish(score) }
        }
    }

    private var resultView: some View {
        let correct = records.filter(\.correct).count
        return ScrollView {
            VStack(spacing: 16) {
                Text(correct == questions.count ? "🏆" : correct * 2 >= questions.count ? "🎉" : "💪")
                    .font(.system(size: 90))
                Text("\(questions.count)問中 \(correct)問 正解").font(.title.bold())
                Text("スコア \(score)点").font(.title2)
                let misses = records.filter { !$0.correct }
                if !misses.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("まちがえた問題").font(.headline)
                        ForEach(misses) { r in
                            HStack {
                                if let big = r.question.big { Text(big) }
                                Text(r.question.prompt).font(.subheadline)
                                Spacer()
                                Text(r.question.answer).font(.subheadline.bold()).foregroundStyle(.green)
                            }
                            Divider()
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                Button("閉じる") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }
}
