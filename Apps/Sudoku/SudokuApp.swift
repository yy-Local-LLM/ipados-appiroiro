import SwiftUI

@main
struct SudokuApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

@Observable
final class SudokuGame {
    var puzzle: [Int] = Array(repeating: 0, count: 81)
    var solution: [Int] = Array(repeating: 0, count: 81)
    var values: [Int] = Array(repeating: 0, count: 81)
    var notes: [Set<Int>] = Array(repeating: [], count: 81)
    var selected: Int?
    var noteMode = false
    var mistakes = 0
    var isGenerating = false
    var startDate = Date()
    var finishedTime: TimeInterval?
    var difficulty: SudokuDifficulty = .normal
    private var undoStack: [([Int], [Set<Int>])] = []

    var isSolved: Bool { values == solution && !values.contains(0) }

    func newGame(_ difficulty: SudokuDifficulty) {
        self.difficulty = difficulty
        isGenerating = true
        Task.detached {
            let result = SudokuEngine.generate(clues: difficulty.clues)
            await MainActor.run {
                self.puzzle = result.puzzle
                self.solution = result.solution
                self.values = result.puzzle
                self.notes = Array(repeating: [], count: 81)
                self.selected = nil
                self.mistakes = 0
                self.undoStack = []
                self.startDate = .now
                self.finishedTime = nil
                self.isGenerating = false
            }
        }
    }

    func isGiven(_ i: Int) -> Bool { puzzle[i] != 0 }

    func input(_ n: Int) {
        guard let i = selected, !isGiven(i), finishedTime == nil else { return }
        undoStack.append((values, notes))
        if noteMode {
            if notes[i].contains(n) { notes[i].remove(n) } else { notes[i].insert(n) }
            values[i] = 0
        } else {
            values[i] = values[i] == n ? 0 : n
            notes[i] = []
            if values[i] != 0 && values[i] != solution[i] { mistakes += 1 }
            if values[i] == solution[i] { clearNotes(around: i, value: n) }
            if isSolved { finishedTime = Date().timeIntervalSince(startDate) }
        }
    }

    func erase() {
        guard let i = selected, !isGiven(i) else { return }
        undoStack.append((values, notes))
        values[i] = 0
        notes[i] = []
    }

    func undo() {
        guard let last = undoStack.popLast() else { return }
        values = last.0
        notes = last.1
    }

    func hint() {
        guard finishedTime == nil else { return }
        let target = selected.flatMap { values[$0] != solution[$0] ? $0 : nil }
            ?? (0..<81).filter { values[$0] != solution[$0] }.randomElement()
        guard let i = target else { return }
        undoStack.append((values, notes))
        values[i] = solution[i]
        notes[i] = []
        selected = i
        if isSolved { finishedTime = Date().timeIntervalSince(startDate) }
    }

    private func clearNotes(around i: Int, value: Int) {
        let r = i / 9, c = i % 9
        for j in 0..<81 {
            let rr = j / 9, cc = j % 9
            if rr == r || cc == c || (rr / 3 == r / 3 && cc / 3 == c / 3) {
                notes[j].remove(value)
            }
        }
    }

    func remaining(_ n: Int) -> Int { 9 - values.filter { $0 == n }.count }
}

struct ContentView: View {
    @State private var game = SudokuGame()
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationStack {
            Group {
                if sizeClass == .regular {
                    HStack(alignment: .top, spacing: 32) {
                        BoardView(game: game)
                        VStack(spacing: 20) {
                            statusBar
                            ControlsView(game: game)
                            NumberPad(game: game, columns: 3)
                        }
                        .frame(width: 300)
                    }
                } else {
                    VStack(spacing: 16) {
                        statusBar
                        BoardView(game: game)
                        ControlsView(game: game)
                        NumberPad(game: game, columns: 9)
                    }
                }
            }
            .padding()
            .overlay {
                if game.isGenerating {
                    ProgressView("問題を作成中…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .navigationTitle("数独")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    ForEach(SudokuDifficulty.allCases) { d in
                        Button(d.rawValue) { game.newGame(d) }
                    }
                } label: {
                    Label("新しいゲーム", systemImage: "plus.square")
                }
            }
            .onAppear {
                if game.solution.allSatisfy({ $0 == 0 }) { game.newGame(.normal) }
            }
            .alert("クリア！🎉", isPresented: Binding(get: { game.finishedTime != nil && !game.isGenerating },
                                                    set: { _ in })) {
                Button("もう一度") { game.newGame(game.difficulty) }
                Button("閉じる", role: .cancel) {}
            } message: {
                let t = Int(game.finishedTime ?? 0)
                Text("タイム \(t / 60)分\(t % 60)秒 ・ ミス \(game.mistakes)回")
            }
        }
    }

    private var statusBar: some View {
        HStack {
            Text(game.difficulty.rawValue).font(.headline)
            Spacer()
            Text("ミス: \(game.mistakes)").foregroundStyle(game.mistakes > 0 ? Color.red : Color.secondary)
            Spacer()
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let t = Int(game.finishedTime ?? ctx.date.timeIntervalSince(game.startDate))
                Text(String(format: "%02d:%02d", t / 60, t % 60)).monospacedDigit()
            }
        }
    }
}

struct BoardView: View {
    let game: SudokuGame

    var body: some View {
        GeometryReader { geo in
            let cell = geo.size.width / 9
            let sel = game.selected
            let selValue = sel.map { game.values[$0] } ?? 0
            ZStack {
                VStack(spacing: 0) {
                    ForEach(0..<9, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(0..<9, id: \.self) { c in
                                let i = r * 9 + c
                                CellView(game: game, index: i, size: cell,
                                         highlighted: sel.map { related($0, i) } ?? false,
                                         sameValue: selValue != 0 && game.values[i] == selValue)
                                    .onTapGesture { game.selected = i }
                            }
                        }
                    }
                }
                Path { p in
                    for k in 0...9 {
                        let pos = cell * CGFloat(k)
                        p.move(to: CGPoint(x: pos, y: 0))
                        p.addLine(to: CGPoint(x: pos, y: geo.size.width))
                        p.move(to: CGPoint(x: 0, y: pos))
                        p.addLine(to: CGPoint(x: geo.size.width, y: pos))
                    }
                }
                .stroke(Color.secondary.opacity(0.4), lineWidth: 0.5)
                Path { p in
                    for k in stride(from: 0, through: 9, by: 3) {
                        let pos = cell * CGFloat(k)
                        p.move(to: CGPoint(x: pos, y: 0))
                        p.addLine(to: CGPoint(x: pos, y: geo.size.width))
                        p.move(to: CGPoint(x: 0, y: pos))
                        p.addLine(to: CGPoint(x: geo.size.width, y: pos))
                    }
                }
                .stroke(Color.primary, lineWidth: 2)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 600)
    }

    private func related(_ a: Int, _ b: Int) -> Bool {
        let (ra, ca, rb, cb) = (a / 9, a % 9, b / 9, b % 9)
        return ra == rb || ca == cb || (ra / 3 == rb / 3 && ca / 3 == cb / 3)
    }
}

struct CellView: View {
    let game: SudokuGame
    let index: Int
    let size: CGFloat
    let highlighted: Bool
    let sameValue: Bool

    var body: some View {
        let value = game.values[index]
        let isSelected = game.selected == index
        let wrong = value != 0 && value != game.solution[index]
        ZStack {
            Rectangle().fill(
                isSelected ? Color.blue.opacity(0.35)
                : sameValue ? Color.blue.opacity(0.2)
                : highlighted ? Color.blue.opacity(0.08)
                : Color(.systemBackground)
            )
            if value != 0 {
                Text("\(value)")
                    .font(.system(size: size * 0.6, weight: game.isGiven(index) ? .bold : .regular, design: .rounded))
                    .foregroundStyle(wrong ? Color.red : game.isGiven(index) ? Color.primary : Color.blue)
            } else if !game.notes[index].isEmpty {
                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(1...3, id: \.self) { c in
                                let n = r * 3 + c
                                Text(game.notes[index].contains(n) ? "\(n)" : " ")
                                    .font(.system(size: size * 0.22))
                                    .foregroundStyle(.secondary)
                                    .frame(width: size / 3, height: size / 3)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
    }
}

struct ControlsView: View {
    @Bindable var game: SudokuGame

    var body: some View {
        HStack(spacing: 12) {
            control("元に戻す", "arrow.uturn.backward") { game.undo() }
            control("消す", "eraser") { game.erase() }
            control(game.noteMode ? "メモ ON" : "メモ OFF", game.noteMode ? "pencil.circle.fill" : "pencil.circle") {
                game.noteMode.toggle()
            }
            control("ヒント", "lightbulb") { game.hint() }
        }
    }

    private func control(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title2)
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

struct NumberPad: View {
    let game: SudokuGame
    let columns: Int

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
            ForEach(1...9, id: \.self) { n in
                let left = game.remaining(n)
                Button {
                    game.input(n)
                } label: {
                    VStack(spacing: 0) {
                        Text("\(n)").font(.system(size: columns == 9 ? 26 : 34, weight: .medium, design: .rounded))
                        Text("\(left)").font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: columns == 9 ? 54 : 70)
                    .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .opacity(left == 0 ? 0.3 : 1)
            }
        }
    }
}
