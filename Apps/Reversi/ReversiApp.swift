import SwiftUI

@main
struct ReversiApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum Stone: Equatable {
    case black, white
    var opponent: Stone { self == .black ? .white : .black }
    var name: String { self == .black ? "黒" : "白" }
}

struct Board {
    static let size = 8
    var cells: [[Stone?]]

    init() {
        cells = Array(repeating: Array(repeating: nil, count: Board.size), count: Board.size)
        cells[3][3] = .white
        cells[4][4] = .white
        cells[3][4] = .black
        cells[4][3] = .black
    }

    static let directions = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]

    func inBounds(_ r: Int, _ c: Int) -> Bool { r >= 0 && r < Board.size && c >= 0 && c < Board.size }

    func flips(row: Int, col: Int, for stone: Stone) -> [(Int, Int)] {
        guard cells[row][col] == nil else { return [] }
        var result: [(Int, Int)] = []
        for (dr, dc) in Board.directions {
            var line: [(Int, Int)] = []
            var r = row + dr, c = col + dc
            while inBounds(r, c), cells[r][c] == stone.opponent {
                line.append((r, c))
                r += dr
                c += dc
            }
            if !line.isEmpty, inBounds(r, c), cells[r][c] == stone {
                result += line
            }
        }
        return result
    }

    func validMoves(for stone: Stone) -> [(Int, Int)] {
        var moves: [(Int, Int)] = []
        for r in 0..<Board.size {
            for c in 0..<Board.size where !flips(row: r, col: c, for: stone).isEmpty {
                moves.append((r, c))
            }
        }
        return moves
    }

    mutating func place(row: Int, col: Int, stone: Stone) -> Bool {
        let f = flips(row: row, col: col, for: stone)
        guard !f.isEmpty else { return false }
        cells[row][col] = stone
        for (r, c) in f { cells[r][c] = stone }
        return true
    }

    func count(_ stone: Stone) -> Int { cells.joined().filter { $0 == stone }.count }
}

/// 位置の重みテーブル (角が強く、角の隣は弱い)
let weights: [[Int]] = [
    [120, -20, 20, 5, 5, 20, -20, 120],
    [-20, -40, -5, -5, -5, -5, -40, -20],
    [20, -5, 15, 3, 3, 15, -5, 20],
    [5, -5, 3, 3, 3, 3, -5, 5],
    [5, -5, 3, 3, 3, 3, -5, 5],
    [20, -5, 15, 3, 3, 15, -5, 20],
    [-20, -40, -5, -5, -5, -5, -40, -20],
    [120, -20, 20, 5, 5, 20, -20, 120],
]

enum Difficulty: String, CaseIterable, Identifiable {
    case easy = "かんたん", normal = "ふつう", hard = "つよい"
    var id: String { rawValue }
}

struct AI {
    static func evaluate(_ board: Board, for stone: Stone) -> Int {
        var score = 0
        for r in 0..<8 {
            for c in 0..<8 {
                if board.cells[r][c] == stone { score += weights[r][c] }
                else if board.cells[r][c] == stone.opponent { score -= weights[r][c] }
            }
        }
        let mobility = board.validMoves(for: stone).count - board.validMoves(for: stone.opponent).count
        return score + mobility * 5
    }

    static func minimax(_ board: Board, depth: Int, alpha: Int, beta: Int, current: Stone, me: Stone) -> Int {
        let moves = board.validMoves(for: current)
        if depth == 0 || (moves.isEmpty && board.validMoves(for: current.opponent).isEmpty) {
            return evaluate(board, for: me)
        }
        if moves.isEmpty {
            return minimax(board, depth: depth - 1, alpha: alpha, beta: beta, current: current.opponent, me: me)
        }
        var alpha = alpha, beta = beta
        if current == me {
            var best = Int.min
            for (r, c) in moves {
                var b = board
                _ = b.place(row: r, col: c, stone: current)
                best = max(best, minimax(b, depth: depth - 1, alpha: alpha, beta: beta, current: current.opponent, me: me))
                alpha = max(alpha, best)
                if beta <= alpha { break }
            }
            return best
        } else {
            var best = Int.max
            for (r, c) in moves {
                var b = board
                _ = b.place(row: r, col: c, stone: current)
                best = min(best, minimax(b, depth: depth - 1, alpha: alpha, beta: beta, current: current.opponent, me: me))
                beta = min(beta, best)
                if beta <= alpha { break }
            }
            return best
        }
    }

    static func bestMove(_ board: Board, for stone: Stone, difficulty: Difficulty) -> (Int, Int)? {
        let moves = board.validMoves(for: stone)
        guard !moves.isEmpty else { return nil }
        switch difficulty {
        case .easy:
            return moves.randomElement()
        case .normal, .hard:
            let depth = difficulty == .normal ? 2 : 4
            var bestScore = Int.min
            var best = moves[0]
            for (r, c) in moves.shuffled() {
                var b = board
                _ = b.place(row: r, col: c, stone: stone)
                let s = minimax(b, depth: depth - 1, alpha: Int.min, beta: Int.max, current: stone.opponent, me: stone)
                if s > bestScore {
                    bestScore = s
                    best = (r, c)
                }
            }
            return best
        }
    }
}

struct ContentView: View {
    @State private var board = Board()
    @State private var turn: Stone = .black
    @State private var vsCPU = true
    @State private var difficulty: Difficulty = .normal
    @State private var message = "黒の番です"
    @State private var gameOver = false
    @State private var thinking = false
    @State private var lastMove: (Int, Int)?
    @State private var history: [(Board, Stone)] = []

    private let humanStone: Stone = .black

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                scoreBar
                boardView
                Text(message)
                    .font(.headline)
                    .frame(height: 24)
                HStack {
                    Picker("対戦", selection: $vsCPU) {
                        Text("CPU対戦").tag(true)
                        Text("2人対戦").tag(false)
                    }
                    .pickerStyle(.segmented)
                    if vsCPU {
                        Picker("強さ", selection: $difficulty) {
                            ForEach(Difficulty.allCases) { Text($0.rawValue).tag($0) }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 700)
            .navigationTitle("リバーシ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("待った", systemImage: "arrow.uturn.backward") { undo() }
                        .disabled(history.isEmpty || thinking)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新しいゲーム") { reset() }
                }
            }
            .onChange(of: vsCPU) { _, _ in reset() }
        }
    }

    private var scoreBar: some View {
        HStack {
            scoreChip(.black)
            Spacer()
            scoreChip(.white)
        }
    }

    private func scoreChip(_ stone: Stone) -> some View {
        HStack {
            Circle()
                .fill(stone == .black ? Color.black : Color.white)
                .overlay(Circle().stroke(Color.gray, lineWidth: 1))
                .frame(width: 28, height: 28)
            Text("\(board.count(stone))")
                .font(.title.bold())
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(turn == stone && !gameOver ? Color.yellow.opacity(0.35) : Color.clear, in: Capsule())
    }

    private var boardView: some View {
        let valid = board.validMoves(for: turn)
        let showHints = !gameOver && (!vsCPU || turn == humanStone)
        return GeometryReader { geo in
            let cell = geo.size.width / CGFloat(Board.size)
            VStack(spacing: 0) {
                ForEach(0..<Board.size, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<Board.size, id: \.self) { c in
                            ZStack {
                                Rectangle()
                                    .fill(Color(red: 0.1, green: 0.5, blue: 0.25))
                                    .border(Color.black.opacity(0.6), width: 0.5)
                                if let stone = board.cells[r][c] {
                                    Circle()
                                        .fill(stone == .black ? Color.black.gradient : Color.white.gradient)
                                        .padding(cell * 0.1)
                                        .shadow(radius: 2, y: 2)
                                        .transition(.scale)
                                    if let lastMove, lastMove == (r, c) {
                                        Circle().fill(Color.red).frame(width: cell * 0.15)
                                    }
                                } else if showHints, valid.contains(where: { $0 == (r, c) }) {
                                    Circle()
                                        .fill(Color.black.opacity(0.18))
                                        .frame(width: cell * 0.3)
                                }
                            }
                            .frame(width: cell, height: cell)
                            .contentShape(Rectangle())
                            .onTapGesture { humanTap(r, c) }
                        }
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(radius: 8)
    }

    private func humanTap(_ r: Int, _ c: Int) {
        guard !gameOver, !thinking else { return }
        if vsCPU && turn != humanStone { return }
        play(r, c)
    }

    private func play(_ r: Int, _ c: Int) {
        var next = board
        guard next.place(row: r, col: c, stone: turn) else { return }
        history.append((board, turn))
        withAnimation(.spring(duration: 0.3)) {
            board = next
            lastMove = (r, c)
        }
        advanceTurn()
    }

    private func advanceTurn() {
        let next = turn.opponent
        if !board.validMoves(for: next).isEmpty {
            turn = next
            message = "\(turn.name)の番です"
        } else if !board.validMoves(for: turn).isEmpty {
            message = "\(next.name)はパス！ \(turn.name)の番です"
        } else {
            finish()
            return
        }
        if vsCPU && turn != humanStone { cpuMove() }
    }

    private func cpuMove() {
        thinking = true
        let snapshot = board
        let stone = turn
        let level = difficulty
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            let move = await Task.detached { AI.bestMove(snapshot, for: stone, difficulty: level) }.value
            await MainActor.run {
                thinking = false
                if let m = move { play(m.0, m.1) }
            }
        }
    }

    private func finish() {
        gameOver = true
        let b = board.count(.black), w = board.count(.white)
        message = b == w ? "引き分け！ \(b) - \(w)" : "\(b > w ? "黒" : "白")の勝ち！ \(b) - \(w)"
    }

    private func undo() {
        // CPU戦では人間の手番まで戻す
        guard !history.isEmpty else { return }
        var (prevBoard, prevTurn) = history.removeLast()
        while vsCPU && prevTurn != humanStone && !history.isEmpty {
            (prevBoard, prevTurn) = history.removeLast()
        }
        board = prevBoard
        turn = prevTurn
        gameOver = false
        lastMove = nil
        message = "\(turn.name)の番です"
    }

    private func reset() {
        withAnimation {
            board = Board()
            turn = .black
            gameOver = false
            lastMove = nil
            history = []
            message = "黒の番です"
        }
    }
}
