import SwiftUI

@main
struct ScoreBoardApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct PlayerScore: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var colorIndex: Int
    var score: Int = 0
}

struct ScoreLog: Identifiable, Codable {
    var id = UUID()
    let playerID: UUID
    let delta: Int
    let date: Date
}

let playerColors: [Color] = [.red, .blue, .green, .orange, .purple, .pink, .teal, .yellow]

struct ContentView: View {
    @AppStorage("players") private var playersData = Data()
    @State private var players: [PlayerScore] = []
    @State private var logs: [ScoreLog] = []
    @State private var stepValues = [1, 5, 10]
    @State private var showingSettings = false
    @State private var highestWins = true
    @State private var customDelta: PlayerScore?
    @State private var customText = ""

    private var ranking: [UUID: Int] {
        let sorted = players.sorted { highestWins ? $0.score > $1.score : $0.score < $1.score }
        var result: [UUID: Int] = [:]
        for (i, p) in sorted.enumerated() {
            if i > 0, sorted[i - 1].score == p.score, let prev = result[sorted[i - 1].id] {
                result[p.id] = prev
            } else {
                result[p.id] = i + 1
            }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let columns = geo.size.width > geo.size.height ? min(players.count, 4) : (players.count > 2 ? 2 : 1)
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: max(columns, 1)), spacing: 12) {
                        ForEach($players) { $player in
                            PlayerTile(player: $player, rank: ranking[player.id] ?? 0, steps: stepValues,
                                       onChange: { delta in change(player.id, delta) },
                                       onCustom: { customDelta = player })
                        }
                    }
                    .padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("スコアボード")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(logs.isEmpty)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        guard players.count < 8 else { return }
                        withAnimation {
                            players.append(PlayerScore(name: "プレイヤー\(players.count + 1)", colorIndex: players.count % playerColors.count))
                        }
                    } label: {
                        Image(systemName: "person.badge.plus")
                    }
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsSheet(players: $players, logs: $logs, highestWins: $highestWins, steps: $stepValues)
            }
            .alert("点数を入力", isPresented: Binding(get: { customDelta != nil }, set: { if !$0 { customDelta = nil } })) {
                TextField("例: 25 または -10", text: $customText)
                    .keyboardType(.numbersAndPunctuation)
                Button("加算") {
                    if let p = customDelta, let delta = Int(customText) { change(p.id, delta) }
                    customDelta = nil
                    customText = ""
                }
                Button("キャンセル", role: .cancel) {
                    customDelta = nil
                    customText = ""
                }
            } message: {
                Text("\(customDelta?.name ?? "") に加算する点数 (マイナスも可)")
            }
            .onAppear(perform: load)
            .onChange(of: players) { _, p in playersData = (try? JSONEncoder().encode(p)) ?? Data() }
        }
    }

    private func change(_ id: UUID, _ delta: Int) {
        guard let i = players.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.snappy) { players[i].score += delta }
        logs.append(ScoreLog(playerID: id, delta: delta, date: .now))
    }

    private func undo() {
        guard let last = logs.popLast(), let i = players.firstIndex(where: { $0.id == last.playerID }) else { return }
        withAnimation { players[i].score -= last.delta }
    }

    private func load() {
        players = (try? JSONDecoder().decode([PlayerScore].self, from: playersData))
            ?? [PlayerScore(name: "プレイヤー1", colorIndex: 0), PlayerScore(name: "プレイヤー2", colorIndex: 1)]
    }
}

struct PlayerTile: View {
    @Binding var player: PlayerScore
    let rank: Int
    let steps: [Int]
    let onChange: (Int) -> Void
    let onCustom: () -> Void

    private var color: Color { playerColors[player.colorIndex % playerColors.count] }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(rank == 1 ? "👑" : "\(rank)位")
                    .font(.headline)
                TextField("名前", text: $player.name)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            Text("\(player.score)")
                .font(.system(size: 80, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .foregroundStyle(.white)
                .contentTransition(.numericText(value: Double(player.score)))
                .frame(maxWidth: .infinity, minHeight: 100)
                .contentShape(Rectangle())
                .onTapGesture { onChange(steps.first ?? 1) }
                .onLongPressGesture { onCustom() }
            HStack(spacing: 6) {
                ForEach(steps, id: \.self) { s in
                    Button("-\(s)") { onChange(-s) }
                }
            }
            .buttonStyle(.bordered)
            .tint(.white)
            HStack(spacing: 6) {
                ForEach(steps, id: \.self) { s in
                    Button("+\(s)") { onChange(s) }
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.white.opacity(0.3))
        }
        .font(.subheadline.bold())
        .padding()
        .background(color.gradient, in: RoundedRectangle(cornerRadius: 24))
        .sensoryFeedback(.impact(weight: .light), trigger: player.score)
    }
}

struct SettingsSheet: View {
    @Binding var players: [PlayerScore]
    @Binding var logs: [ScoreLog]
    @Binding var highestWins: Bool
    @Binding var steps: [Int]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("プレイヤー") {
                    ForEach($players) { $p in
                        HStack {
                            Circle().fill(playerColors[p.colorIndex % playerColors.count]).frame(width: 20)
                                .onTapGesture { p.colorIndex = (p.colorIndex + 1) % playerColors.count }
                            TextField("名前", text: $p.name)
                            Text("\(p.score)").monospacedDigit()
                        }
                    }
                    .onDelete { players.remove(atOffsets: $0) }
                    .onMove { players.move(fromOffsets: $0, toOffset: $1) }
                }
                Section("ルール") {
                    Picker("勝ち", selection: $highestWins) {
                        Text("高得点が勝ち").tag(true)
                        Text("低得点が勝ち (ゴルフ等)").tag(false)
                    }
                    Picker("ボタンの点数", selection: $steps) {
                        Text("1 / 5 / 10").tag([1, 5, 10])
                        Text("1 / 2 / 3").tag([1, 2, 3])
                        Text("10 / 50 / 100").tag([10, 50, 100])
                        Text("100 / 500 / 1000").tag([100, 500, 1000])
                    }
                }
                Section {
                    Button("スコアをすべて0に") {
                        for i in players.indices { players[i].score = 0 }
                        logs = []
                    }
                    Button("全員を削除", role: .destructive) {
                        players = []
                        logs = []
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button("完了") { dismiss() } }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
