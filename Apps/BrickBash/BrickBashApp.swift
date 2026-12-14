import SwiftUI

@main
struct BrickBashApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .statusBarHidden()
        }
    }
}

struct Brick: Identifiable {
    let id = UUID()
    var rect: CGRect
    var hits: Int
    let color: Color
}

struct Ball {
    var position: CGPoint
    var velocity: CGVector
    let radius: CGFloat = 8
}

enum PowerKind: CaseIterable {
    case wide, multi, slow
    var label: String {
        switch self {
        case .wide: "W"
        case .multi: "M"
        case .slow: "S"
        }
    }
    var color: Color {
        switch self {
        case .wide: .blue
        case .multi: .pink
        case .slow: .green
        }
    }
}

struct PowerUp: Identifiable {
    let id = UUID()
    var position: CGPoint
    let kind: PowerKind
}

/// フィールドは 0...1000 × 0...1400 の論理座標で計算し、描画時に拡大縮小する
@Observable
final class BrickGame {
    static let width: CGFloat = 1000
    static let height: CGFloat = 1400

    var bricks: [Brick] = []
    var balls: [Ball] = []
    var powerUps: [PowerUp] = []
    var paddleX: CGFloat = 500
    var paddleWidth: CGFloat = 180
    let paddleY: CGFloat = 1300
    var lives = 3
    var score = 0
    var level = 1
    var launched = false
    var isOver = false
    var speedFactor: CGFloat = 1
    private var wideUntil: Date?
    private var slowUntil: Date?

    init() { setupLevel() }

    func setupLevel() {
        bricks = []
        let rows = min(4 + level, 9)
        let cols = 8
        let gap: CGFloat = 8
        let bw = (BrickGame.width - gap * CGFloat(cols + 1)) / CGFloat(cols)
        let bh: CGFloat = 44
        for r in 0..<rows {
            for c in 0..<cols {
                // レベルに応じて形を変える
                if level % 3 == 2 && (r + c) % 2 == 1 { continue }
                if level % 3 == 0 && abs(c - cols / 2) + r < 2 { continue }
                let rect = CGRect(x: gap + CGFloat(c) * (bw + gap), y: 160 + CGFloat(r) * (bh + gap), width: bw, height: bh)
                let hits = r < level / 2 ? 2 : 1
                bricks.append(Brick(rect: rect, hits: hits, color: Color(hue: Double(r) / Double(rows) * 0.8, saturation: 0.75, brightness: 0.95)))
            }
        }
        resetBall()
    }

    func resetBall() {
        launched = false
        powerUps = []
        balls = [Ball(position: CGPoint(x: paddleX, y: paddleY - 20), velocity: .zero)]
    }

    func launch() {
        guard !launched, !isOver else { return }
        launched = true
        let speed: CGFloat = 700 + CGFloat(level) * 60
        let angle = Double.random(in: -0.5...0.5)
        balls = balls.map { var b = $0; b.velocity = CGVector(dx: speed * sin(angle), dy: -speed * cos(angle)); return b }
    }

    func movePaddle(to x: CGFloat) {
        paddleX = min(max(x, paddleWidth / 2), BrickGame.width - paddleWidth / 2)
        if !launched {
            for i in balls.indices { balls[i].position.x = paddleX }
        }
    }

    func update(dt: CGFloat) {
        guard launched, !isOver else { return }
        let now = Date()
        if let w = wideUntil, now > w { paddleWidth = 180; wideUntil = nil }
        if let s = slowUntil, now > s { speedFactor = 1; slowUntil = nil }

        var survivors: [Ball] = []
        for var ball in balls {
            // サブステップでトンネリング防止
            let steps = 4
            var alive = true
            for _ in 0..<steps {
                let sdt = dt / CGFloat(steps) * speedFactor
                ball.position.x += ball.velocity.dx * sdt
                ball.position.y += ball.velocity.dy * sdt
                collideWalls(&ball)
                collidePaddle(&ball)
                collideBricks(&ball)
                if ball.position.y > BrickGame.height + 40 { alive = false; break }
            }
            if alive { survivors.append(ball) }
        }
        balls = survivors

        // パワーアップの落下
        for i in powerUps.indices { powerUps[i].position.y += 300 * dt }
        let caught = powerUps.filter { abs($0.position.y - paddleY) < 24 && abs($0.position.x - paddleX) < paddleWidth / 2 + 20 }
        for p in caught { apply(p.kind) }
        powerUps.removeAll { p in caught.contains { $0.id == p.id } || p.position.y > BrickGame.height }

        if balls.isEmpty {
            lives -= 1
            if lives <= 0 { isOver = true } else { resetBall() }
        }
        if bricks.isEmpty {
            level += 1
            setupLevel()
        }
    }

    private func collideWalls(_ b: inout Ball) {
        if b.position.x < b.radius { b.position.x = b.radius; b.velocity.dx = abs(b.velocity.dx) }
        if b.position.x > BrickGame.width - b.radius { b.position.x = BrickGame.width - b.radius; b.velocity.dx = -abs(b.velocity.dx) }
        if b.position.y < b.radius { b.position.y = b.radius; b.velocity.dy = abs(b.velocity.dy) }
    }

    private func collidePaddle(_ b: inout Ball) {
        let top = paddleY - 12
        guard b.velocity.dy > 0, b.position.y + b.radius >= top, b.position.y < paddleY + 12,
              abs(b.position.x - paddleX) <= paddleWidth / 2 + b.radius else { return }
        // 当たった位置で反射角を変える
        let offset = (b.position.x - paddleX) / (paddleWidth / 2)
        let speed = hypot(b.velocity.dx, b.velocity.dy) * 1.01
        let angle = Double(offset) * 1.05
        b.velocity = CGVector(dx: speed * CGFloat(sin(angle)), dy: -speed * CGFloat(cos(angle)))
        b.position.y = top - b.radius
    }

    private func collideBricks(_ b: inout Ball) {
        let ballRect = CGRect(x: b.position.x - b.radius, y: b.position.y - b.radius, width: b.radius * 2, height: b.radius * 2)
        guard let i = bricks.firstIndex(where: { $0.rect.intersects(ballRect) }) else { return }
        let r = bricks[i].rect
        let overlapX = min(ballRect.maxX - r.minX, r.maxX - ballRect.minX)
        let overlapY = min(ballRect.maxY - r.minY, r.maxY - ballRect.minY)
        if overlapX < overlapY {
            b.velocity.dx = -b.velocity.dx
            b.position.x += b.velocity.dx > 0 ? overlapX : -overlapX
        } else {
            b.velocity.dy = -b.velocity.dy
            b.position.y += b.velocity.dy > 0 ? overlapY : -overlapY
        }
        bricks[i].hits -= 1
        if bricks[i].hits <= 0 {
            score += 10 * level
            if Int.random(in: 0..<8) == 0 {
                powerUps.append(PowerUp(position: CGPoint(x: r.midX, y: r.midY), kind: PowerKind.allCases.randomElement()!))
            }
            bricks.remove(at: i)
        } else {
            score += 2
        }
    }

    private func apply(_ kind: PowerKind) {
        switch kind {
        case .wide:
            paddleWidth = 300
            wideUntil = Date().addingTimeInterval(12)
        case .slow:
            speedFactor = 0.6
            slowUntil = Date().addingTimeInterval(8)
        case .multi:
            guard let first = balls.first else { return }
            for a in [-0.4, 0.4] {
                var nb = first
                let speed = hypot(first.velocity.dx, first.velocity.dy)
                let base = atan2(Double(first.velocity.dx), Double(-first.velocity.dy)) + a
                nb.velocity = CGVector(dx: speed * CGFloat(sin(base)), dy: -speed * CGFloat(cos(base)))
                balls.append(nb)
            }
        }
    }

    func restart() {
        lives = 3
        score = 0
        level = 1
        isOver = false
        paddleWidth = 180
        speedFactor = 1
        setupLevel()
    }
}

struct ContentView: View {
    @State private var game = BrickGame()
    @State private var lastTick: Date?
    @AppStorage("brickHigh") private var highScore = 0

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / BrickGame.width, geo.size.height / BrickGame.height)
            let fieldSize = CGSize(width: BrickGame.width * scale, height: BrickGame.height * scale)
            VStack {
                HStack {
                    Text("SCORE \(game.score)").monospacedDigit()
                    Spacer()
                    Text("LEVEL \(game.level)")
                    Spacer()
                    Text(String(repeating: "❤️", count: max(game.lives, 0)))
                }
                .font(.headline)
                .padding(.horizontal)
                TimelineView(.animation(paused: game.isOver)) { timeline in
                    Canvas { ctx, _ in
                        ctx.scaleBy(x: scale, y: scale)
                        ctx.fill(Path(CGRect(x: 0, y: 0, width: BrickGame.width, height: BrickGame.height)),
                                 with: .linearGradient(Gradient(colors: [Color(red: 0.05, green: 0.05, blue: 0.2), .black]),
                                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: BrickGame.height)))
                        for brick in game.bricks {
                            ctx.fill(Path(roundedRect: brick.rect, cornerRadius: 8), with: .color(brick.color.opacity(brick.hits > 1 ? 1 : 0.8)))
                            if brick.hits > 1 {
                                ctx.stroke(Path(roundedRect: brick.rect.insetBy(dx: 4, dy: 4), cornerRadius: 6), with: .color(.white), lineWidth: 3)
                            }
                        }
                        for p in game.powerUps {
                            let r = CGRect(x: p.position.x - 22, y: p.position.y - 14, width: 44, height: 28)
                            ctx.fill(Path(roundedRect: r, cornerRadius: 14), with: .color(p.kind.color))
                            ctx.draw(Text(p.kind.label).font(.system(size: 20, weight: .heavy)).foregroundStyle(.white), at: p.position)
                        }
                        let paddle = CGRect(x: game.paddleX - game.paddleWidth / 2, y: game.paddleY - 12, width: game.paddleWidth, height: 24)
                        ctx.fill(Path(roundedRect: paddle, cornerRadius: 12), with: .color(.cyan))
                        for ball in game.balls {
                            ctx.fill(Path(ellipseIn: CGRect(x: ball.position.x - ball.radius, y: ball.position.y - ball.radius,
                                                            width: ball.radius * 2, height: ball.radius * 2)), with: .color(.white))
                        }
                    }
                    .onChange(of: timeline.date) { _, now in
                        let dt = lastTick.map { CGFloat(min(now.timeIntervalSince($0), 1.0 / 30)) } ?? 0
                        lastTick = now
                        game.update(dt: dt)
                        if game.isOver { highScore = max(highScore, game.score) }
                    }
                }
                .frame(width: fieldSize.width, height: fieldSize.height)
                .overlay {
                    if game.isOver {
                        VStack(spacing: 12) {
                            Text("GAME OVER").font(.system(size: 44, weight: .heavy))
                            Text("スコア \(game.score) ・ ハイスコア \(highScore)")
                            Button("もう一度") { game.restart() }
                                .buttonStyle(.borderedProminent)
                        }
                        .padding(30)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                    } else if !game.launched {
                        Text("タップで発射 ・ ドラッグでパドル操作")
                            .font(.headline)
                            .padding()
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { g in game.movePaddle(to: g.location.x / scale) }
                        .onEnded { g in
                            if abs(g.translation.width) < 10 { game.launch() }
                        }
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: game.bricks.count)
    }
}
