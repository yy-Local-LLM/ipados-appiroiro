import SwiftUI

@main
struct GomokuApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum Player: Equatable {
    case black, white
    var other: Player { self == .black ? .white : .black }
    var name: String { self == .black ? "黒" : "白" }
}

struct Point: Hashable {
    let r: Int
    let c: Int
}

struct GomokuBoard {
    let size: Int
    var cells: [[Player?]]

    init(size: Int = 15) {
        self.size = size
        cells = Array(repeating: Array(repeating: nil, count: size), count: size)
    }

    func inBounds(_ r: Int, _ c: Int) -> Bool { r >= 0 && r < size && c >= 0 && c < size }

    static let dirs = [(0, 1), (1, 0), (1, 1), (1, -1)]

    /// (r,c) に stone を置いたと仮定したときの、ある方向の連続数と開いている端の数
    func run(_ r: Int, _ c: Int, _ dr: Int, _ dc: Int, _ stone: Player) -> (count: Int, open: Int) {
        var count = 1
        var open = 0
        var i = 1
        while inBounds(r + dr * i, c + dc * i), cells[r + dr * i][c + dc * i] == stone { count += 1; i += 1 }
        if inBounds(r + dr * i, c + dc * i), cells[r + dr * i][c + dc * i] == nil { open += 1 }
        i = 1
        while inBounds(r - dr * i, c - dc * i), cells[r - dr * i][c - dc * i] == stone { count += 1; i += 1 }
        if inBounds(r - dr * i, c - dc * i), cells[r - dr * i][c - dc * i] == nil { open += 1 }
        return (count, open)
    }

    func winningLine(at p: Point) -> [Point]? {
        guard let stone = cells[p.r][p.c] else { return nil }
        for (dr, dc) in GomokuBoard.dirs {
            var line = [p]
            var i = 1
            while inBounds(p.r + dr * i, p.c + dc * i), cells[p.r + dr * i][p.c + dc * i] == stone {
                line.append(Point(r: p.r + dr * i, c: p.c + dc * i)); i += 1
            }
            i = 1
            while inBounds(p.r - dr * i, p.c - dc * i), cells[p.r - dr * i][p.c - dc * i] == stone {
                line.append(Point(r: p.r - dr * i, c: p.c - dc * i)); i += 1
            }
            if line.count >= 5 { return line }
        }
        return nil
    }

    var isFull: Bool { !cells.joined().contains(where: { $0 == nil }) }
}

enum GomokuAI {
    static func patternScore(_ count: Int, _ open: Int) -> Int {
        if count >= 5 { return 1_000_000 }
        if open == 0 { return 0 }
        switch (count, open) {
        case (4, 2): return 100_000
        case (4, 1): return 10_000
        case (3, 2): return 8_000
        case (3, 1): return 500
        case (2, 2): return 400
        case (2, 1): return 50
        case (1, 2): return 10
        default: return 1
        }
    }

    static func bestMove(_ board: GomokuBoard, for me: Player) -> Point {
        let center = Point(r: board.size / 2, c: board.size / 2)
        var best = center
        var bestScore = -1
        var hasStone = false
        for r in 0..<board.size {
            for c in 0..<board.size where board.cells[r][c] == nil {
                // 既存の石の近く (2マス以内) だけを候補にする
                var near = false
                outer: for dr in -2...2 {
                    for dc in -2...2 where board.inBounds(r + dr, c + dc) && board.cells[r + dr][c + dc] != nil {
                        near = true
                        break outer
                    }
                }
                guard near else { continue }
                hasStone = true
                var attack = 0, defense = 0
                for (dr, dc) in GomokuBoard.dirs {
                    let a = board.run(r, c, dr, dc, me)
                    let d = board.run(r, c, dr, dc, me.other)
                    attack += patternScore(a.count, a.open)
                    defense += patternScore(d.count, d.open)
                }
                let score = attack * 11 / 10 + defense + Int.random(in: 0...3)
                if score > bestScore {
                    bestScore = score
                    best = Point(r: r, c: c)
                }
            }
        }
        return hasStone ? best : center
    }
}

struct ContentView: View {
    @State private var board = GomokuBoard()
    @State private var turn: Player = .black
    @State private var vsCPU = true
    @State private var winner: Player?
    @State private var winLine: Set<Point> = []
    @State private var moves: [Point] = []
    @State private var draw = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack {
                    Label("\(turn.name)の番", systemImage: "circle.fill")
                        .foregroundStyle(turn == .black ? Color.primary : Color.secondary)
                        .font(.headline)
                    Spacer()
                    Picker("モード", selection: $vsCPU) {
                        Text("CPU").tag(true)
                        Text("2人").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                }
                boardView
                if let winner {
                    Text("🎉 \(winner.name)の勝ち！ (\(moves.count)手)")
                        .font(.title2.bold())
                } else if draw {
                    Text("引き分け").font(.title2.bold())
                }
            }
            .padding()
            .frame(maxWidth: 760)
            .navigationTitle("五目並べ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("待った", systemImage: "arrow.uturn.backward") { undo() }
                        .disabled(moves.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新規") { reset() }
                }
            }
            .onChange(of: vsCPU) { _, _ in reset() }
        }
    }

    private var boardView: some View {
        GeometryReader { geo in
            let n = board.size
            let step = geo.size.width / CGFloat(n)
            ZStack(alignment: .topLeading) {
                Color(red: 0.86, green: 0.7, blue: 0.45)
                Path { p in
                    for i in 0..<n {
                        let pos = step * (CGFloat(i) + 0.5)
                        p.move(to: CGPoint(x: step / 2, y: pos))
                        p.addLine(to: CGPoint(x: geo.size.width - step / 2, y: pos))
                        p.move(to: CGPoint(x: pos, y: step / 2))
                        p.addLine(to: CGPoint(x: pos, y: geo.size.width - step / 2))
                    }
                }
                .stroke(Color.black.opacity(0.7), lineWidth: 1)
                ForEach([Point(r: 3, c: 3), Point(r: 3, c: 11), Point(r: 7, c: 7), Point(r: 11, c: 3), Point(r: 11, c: 11)], id: \.self) { star in
                    Circle().fill(.black)
                        .frame(width: 6, height: 6)
                        .position(x: step * (CGFloat(star.c) + 0.5), y: step * (CGFloat(star.r) + 0.5))
                }
                ForEach(0..<n, id: \.self) { r in
                    ForEach(0..<n, id: \.self) { c in
                        if let stone = board.cells[r][c] {
                            Circle()
                                .fill(stone == .black
                                      ? AnyShapeStyle(RadialGradient(colors: [.gray, .black], center: .topLeading, startRadius: 1, endRadius: step))
                                      : AnyShapeStyle(RadialGradient(colors: [.white, Color(white: 0.8)], center: .topLeading, startRadius: 1, endRadius: step)))
                                .frame(width: step * 0.9, height: step * 0.9)
                                .overlay {
                                    if winLine.contains(Point(r: r, c: c)) {
                                        Circle().stroke(Color.red, lineWidth: 3)
                                    } else if moves.last == Point(r: r, c: c) {
                                        Circle().fill(Color.red).frame(width: step * 0.2)
                                    }
                                }
                                .shadow(radius: 1, y: 1)
                                .position(x: step * (CGFloat(c) + 0.5), y: step * (CGFloat(r) + 0.5))
                                .transition(.scale)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                let c = Int(location.x / step)
                let r = Int(location.y / step)
                tap(r, c)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .shadow(radius: 6)
    }

    private func tap(_ r: Int, _ c: Int) {
        guard winner == nil, !draw, board.inBounds(r, c), board.cells[r][c] == nil else { return }
        if vsCPU && turn == .white { return }
        place(Point(r: r, c: c))
        if vsCPU && winner == nil && !draw {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                place(GomokuAI.bestMove(board, for: .white))
            }
        }
    }

    private func place(_ p: Point) {
        guard board.cells[p.r][p.c] == nil else { return }
        withAnimation(.spring(duration: 0.25)) {
            board.cells[p.r][p.c] = turn
        }
        moves.append(p)
        if let line = board.winningLine(at: p) {
            winner = turn
            winLine = Set(line)
        } else if board.isFull {
            draw = true
        } else {
            turn = turn.other
        }
    }

    private func undo() {
        let count = vsCPU ? min(2, moves.count) : 1
        for _ in 0..<count {
            guard let last = moves.popLast() else { break }
            board.cells[last.r][last.c] = nil
        }
        // 黒が先手なので、手数から手番を復元できる
        turn = moves.count.isMultiple(of: 2) ? .black : .white
        winner = nil
        draw = false
        winLine = []
    }

    private func reset() {
        board = GomokuBoard()
        turn = .black
        winner = nil
        draw = false
        winLine = []
        moves = []
    }
}
