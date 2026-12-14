import SwiftUI

@main
struct SnakeGameApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct Cell: Hashable {
    var x: Int
    var y: Int
}

enum Direction {
    case up, down, left, right
    var delta: (Int, Int) {
        switch self {
        case .up: (0, -1)
        case .down: (0, 1)
        case .left: (-1, 0)
        case .right: (1, 0)
        }
    }
    func isOpposite(_ other: Direction) -> Bool {
        switch (self, other) {
        case (.up, .down), (.down, .up), (.left, .right), (.right, .left): true
        default: false
        }
    }
}

@Observable
final class SnakeModel {
    let cols = 20
    let rows = 20
    var snake: [Cell] = []
    var food = Cell(x: 0, y: 0)
    var bonus: Cell?
    var direction: Direction = .right
    private var queued: [Direction] = []
    var score = 0
    var isOver = false
    var isRunning = false
    var wrapWalls = false
    var obstacles: Set<Cell> = []

    init() { reset() }

    var interval: Double { max(0.06, 0.18 - Double(snake.count) * 0.003) }

    func reset() {
        snake = [Cell(x: 6, y: 10), Cell(x: 5, y: 10), Cell(x: 4, y: 10)]
        direction = .right
        queued = []
        score = 0
        isOver = false
        bonus = nil
        obstacles = []
        placeFood()
    }

    func turn(_ d: Direction) {
        let last = queued.last ?? direction
        guard !d.isOpposite(last), d != last, queued.count < 3 else { return }
        queued.append(d)
    }

    private func freeCell() -> Cell {
        let occupied = Set(snake).union(obstacles)
        var c: Cell
        repeat {
            c = Cell(x: Int.random(in: 0..<cols), y: Int.random(in: 0..<rows))
        } while occupied.contains(c) || c == food || c == bonus
        return c
    }

    private func placeFood() { food = freeCell() }

    func step() {
        guard !isOver else { return }
        if !queued.isEmpty { direction = queued.removeFirst() }
        let (dx, dy) = direction.delta
        var head = Cell(x: snake[0].x + dx, y: snake[0].y + dy)
        if wrapWalls {
            head.x = (head.x + cols) % cols
            head.y = (head.y + rows) % rows
        } else if head.x < 0 || head.x >= cols || head.y < 0 || head.y >= rows {
            isOver = true
            return
        }
        if snake.dropLast().contains(head) || obstacles.contains(head) {
            isOver = true
            return
        }
        snake.insert(head, at: 0)
        if head == food {
            score += 10
            placeFood()
            if score % 50 == 0 { bonus = freeCell() }
            if score % 100 == 0 { obstacles.insert(freeCell()) }
        } else if head == bonus {
            score += 50
            bonus = nil
            snake.removeLast()
        } else {
            snake.removeLast()
        }
    }
}

struct ContentView: View {
    @State private var game = SnakeModel()
    @AppStorage("snakeHigh") private var highScore = 0

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("SCORE \(game.score)").font(.title2.bold().monospacedDigit())
                Spacer()
                Text("HI \(highScore)").font(.title3.monospacedDigit()).foregroundStyle(.secondary)
            }
            board
            controls
            HStack {
                Toggle("壁をすり抜け", isOn: $game.wrapWalls).fixedSize()
                Spacer()
                Button(game.isRunning ? "一時停止" : (game.isOver ? "リトライ" : "スタート")) {
                    if game.isOver { game.reset() }
                    game.isRunning.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
        }
        .padding()
        .frame(maxWidth: 600)
        .task(id: game.isRunning) {
            while game.isRunning && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(game.interval))
                game.step()
                if game.isOver {
                    game.isRunning = false
                    highScore = max(highScore, game.score)
                }
            }
        }
        .sensoryFeedback(.impact, trigger: game.score)
        .sensoryFeedback(.error, trigger: game.isOver) { _, new in new }
    }

    private var board: some View {
        GeometryReader { geo in
            let cell = geo.size.width / CGFloat(game.cols)
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.08)))
                for o in game.obstacles {
                    ctx.fill(Path(CGRect(x: CGFloat(o.x) * cell, y: CGFloat(o.y) * cell, width: cell, height: cell)),
                             with: .color(.gray))
                }
                let f = CGRect(x: CGFloat(game.food.x) * cell, y: CGFloat(game.food.y) * cell, width: cell, height: cell)
                ctx.fill(Path(ellipseIn: f.insetBy(dx: cell * 0.12, dy: cell * 0.12)), with: .color(.red))
                if let b = game.bonus {
                    ctx.draw(Text("⭐️").font(.system(size: cell * 0.8)),
                             at: CGPoint(x: (CGFloat(b.x) + 0.5) * cell, y: (CGFloat(b.y) + 0.5) * cell))
                }
                for (i, s) in game.snake.enumerated() {
                    let r = CGRect(x: CGFloat(s.x) * cell, y: CGFloat(s.y) * cell, width: cell, height: cell).insetBy(dx: 1, dy: 1)
                    let t = Double(i) / Double(max(game.snake.count, 1))
                    ctx.fill(Path(roundedRect: r, cornerRadius: cell * 0.3),
                             with: .color(Color(hue: 0.33 - t * 0.15, saturation: 0.8, brightness: i == 0 ? 1 : 0.85 - t * 0.3)))
                }
                if game.isOver {
                    ctx.draw(Text("GAME OVER").font(.system(size: 40, weight: .heavy)).foregroundStyle(.white),
                             at: CGPoint(x: size.width / 2, y: size.height / 2))
                }
            }
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { g in
                        let dx = g.translation.width, dy = g.translation.height
                        if abs(dx) > abs(dy) { game.turn(dx > 0 ? .right : .left) } else { game.turn(dy > 0 ? .down : .up) }
                    }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.5), lineWidth: 2))
    }

    private var controls: some View {
        VStack(spacing: 6) {
            padButton("chevron.up", .up)
            HStack(spacing: 50) {
                padButton("chevron.left", .left)
                padButton("chevron.right", .right)
            }
            padButton("chevron.down", .down)
        }
    }

    private func padButton(_ icon: String, _ d: Direction) -> some View {
        Button {
            game.turn(d)
        } label: {
            Image(systemName: icon)
                .font(.title.bold())
                .frame(width: 64, height: 50)
                .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}
