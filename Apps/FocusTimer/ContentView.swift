import SwiftUI
import Charts

struct ContentView: View {
    @Environment(PomodoroModel.self) private var model
    @State private var showingSettings = false
    private let ticker = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    phaseHeader
                    timerRing
                    controls
                    StatsCard()
                }
                .padding()
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .background(model.phase.color.opacity(0.08).ignoresSafeArea())
            .animation(.easeInOut, value: model.phase)
            .navigationTitle("FocusTimer")
            .toolbar {
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
                    .presentationDetents([.medium, .large])
            }
            .onReceive(ticker) { _ in model.tick() }
        }
    }

    private var phaseHeader: some View {
        VStack(spacing: 12) {
            Label(model.phase.title, systemImage: model.phase.symbol)
                .font(.title2.bold())
                .foregroundStyle(model.phase.color)
            HStack(spacing: 8) {
                ForEach(0..<model.sessionsBeforeLong, id: \.self) { i in
                    Circle()
                        .fill(i < model.completedInSet ? model.phase.color : Color.secondary.opacity(0.3))
                        .frame(width: 10, height: 10)
                }
            }
        }
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(model.phase.color.opacity(0.15), lineWidth: 22)
            Circle()
                .trim(from: 0, to: model.progress)
                .stroke(model.phase.color.gradient, style: StrokeStyle(lineWidth: 22, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: model.progress)
            VStack(spacing: 8) {
                Text(model.timeText)
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(model.isRunning ? "実行中" : "一時停止中")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 280, height: 280)
    }

    private var controls: some View {
        HStack(spacing: 28) {
            CircleButton(symbol: "arrow.counterclockwise", color: .gray) { model.reset() }
            CircleButton(symbol: model.isRunning ? "pause.fill" : "play.fill", color: model.phase.color, size: 88) {
                model.isRunning ? model.pause() : model.start()
            }
            .sensoryFeedback(.impact, trigger: model.isRunning)
            CircleButton(symbol: "forward.end.fill", color: .gray) { model.skip() }
        }
    }
}

struct CircleButton: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 60
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(color.gradient, in: Circle())
                .shadow(color: color.opacity(0.4), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }
}

struct DayStat: Identifiable {
    let date: Date
    let count: Int
    var id: Date { date }
}

struct StatsCard: View {
    @Environment(PomodoroModel.self) private var model

    private var week: [DayStat] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        return (0..<7).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: today)!
            return DayStat(date: d, count: model.count(on: d))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("今日の集中")
                    .font(.headline)
                Spacer()
                Text("\(model.todayCount) 回 / \(model.todayCount * model.focusMinutes) 分")
                    .font(.headline)
                    .foregroundStyle(.red)
            }
            Chart(week) { stat in
                BarMark(x: .value("日", stat.date, unit: .day),
                        y: .value("回数", stat.count))
                    .foregroundStyle(Color.red.gradient)
                    .cornerRadius(6)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                }
            }
            .frame(height: 160)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct SettingsView: View {
    @Environment(PomodoroModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section("時間 (分)") {
                    Stepper("集中: \(model.focusMinutes)分", value: $model.focusMinutes, in: 1...90)
                    Stepper("小休憩: \(model.shortBreakMinutes)分", value: $model.shortBreakMinutes, in: 1...30)
                    Stepper("長休憩: \(model.longBreakMinutes)分", value: $model.longBreakMinutes, in: 1...60)
                    Stepper("長休憩までの回数: \(model.sessionsBeforeLong)", value: $model.sessionsBeforeLong, in: 2...8)
                }
                Section {
                    Toggle("次のフェーズを自動開始", isOn: $model.autoStart)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("完了") {
                    model.saveSettings()
                    dismiss()
                }
            }
        }
    }
}
