import SwiftUI

@main
struct LifeGameApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct Pattern: Identifiable {
    let name: String
    let cells: [(Int, Int)]
    var id: String { name }

    static let all: [Pattern] = [
        Pattern(name: "グライダー", cells: [(0, 1), (1, 2), (2, 0), (2, 1), (2, 2)]),
        Pattern(name: "軽量級宇宙船", cells: [(0, 1), (0, 4), (1, 0), (2, 0), (2, 4), (3, 0), (3, 1), (3, 2), (3, 3)]),
        Pattern(name: "パルサー", cells: {
            var c: [(Int, Int)] = []
            let offs = [2, 3, 4, 8, 9, 10]
            for o in offs {
                for r in [0, 5, 7, 12] { c.append((r, o)) }
                for col in [0, 5, 7, 12] { c.append((o, col)) }
            }
            return c
        }()),
        Pattern(name: "R-ペントミノ", cells: [(0, 1), (0, 2), (1, 0), (1, 1), (2, 1)]),
        Pattern(name: "ダイハード", cells: [(0, 6), (1, 0), (1, 1), (2, 1), (2, 5), (2, 6), (2, 7)]),
        Pattern(name: "どんぐり", cells: [(0, 1), (1, 3), (2, 0), (2, 1), (2, 4), (2, 5), (2, 6)]),
        Pattern(name: "グライダー銃", cells: [
            (4, 0), (4, 1), (5, 0), (5, 1),
            (2, 12), (2, 13), (3, 11), (3, 15), (4, 10), (4, 16), (5, 10), (5, 14), (5, 16), (5, 17), (6, 10), (6, 16), (7, 11), (7, 15), (8, 12), (8, 13),
            (0, 24), (1, 22), (1, 24), (2, 20), (2, 21), (3, 20), (3, 21), (4, 20), (4, 21), (5, 22), (5, 24), (6, 24),
            (2, 34), (2, 35), (3, 34), (3, 35),
        ]),
    ]
}

@Observable
final class Life {
    let rows: Int
    let cols: Int
    var cells: [Bool]
    var ages: [UInt8]
    var generation = 0
    var wrap = true

    init(rows: Int = 60, cols: Int = 60) {
        self.rows = rows
        self.cols = cols
        cells = Array(repeating: false, count: rows * cols)
        ages = Array(repeating: 0, count: rows * cols)
    }

    var population: Int { cells.reduce(0) { $0 + ($1 ? 1 : 0) } }

    func index(_ r: Int, _ c: Int) -> Int? {
        if wrap {
            return ((r + rows) % rows) * cols + ((c + cols) % cols)
        }
        guard r >= 0, r < rows, c >= 0, c < cols else { return nil }
        return r * cols + c
    }

    func step() {
        var next = cells
        for r in 0..<rows {
            for c in 0..<cols {
                var n = 0
                for dr in -1...1 {
                    for dc in -1...1 where !(dr == 0 && dc == 0) {
                        if let i = index(r + dr, c + dc), cells[i] { n += 1 }
                    }
                }
                let i = r * cols + c
                next[i] = cells[i] ? (n == 2 || n == 3) : n == 3
                ages[i] = next[i] ? min(ages[i] &+ 1, 250) : 0
            }
        }
        cells = next
        generation += 1
    }

    func toggle(_ r: Int, _ c: Int, to value: Bool) {
        guard let i = index(r, c) else { return }
        cells[i] = value
        ages[i] = value ? 1 : 0
    }

    func clear() {
        cells = Array(repeating: false, count: rows * cols)
        ages = Array(repeating: 0, count: rows * cols)
        generation = 0
    }

    func randomize(density: Double = 0.25) {
        cells = (0..<(rows * cols)).map { _ in Double.random(in: 0...1) < density }
        ages = cells.map { $0 ? 1 : 0 }
        generation = 0
    }

    func place(_ pattern: Pattern) {
        clear()
        let maxR = pattern.cells.map(\.0).max() ?? 0
        let maxC = pattern.cells.map(\.1).max() ?? 0
        let r0 = (rows - maxR) / 2, c0 = (cols - maxC) / 2
        for (r, c) in pattern.cells { toggle(r0 + r, c0 + c, to: true) }
    }
}

struct ContentView: View {
    @State private var life = Life()
    @State private var running = false
    @State private var speed = 10.0
    @State private var drawValue: Bool?
    @State private var colorful = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Text("世代 \(life.generation)").monospacedDigit()
                    Spacer()
                    Text("個体数 \(life.population)").monospacedDigit()
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)

                GeometryReader { geo in
                    let cell = min(geo.size.width / CGFloat(life.cols), geo.size.height / CGFloat(life.rows))
                    Canvas { ctx, _ in
                        for r in 0..<life.rows {
                            for c in 0..<life.cols {
                                let i = r * life.cols + c
                                guard life.cells[i] else { continue }
                                let rect = CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell - 0.5, height: cell - 0.5)
                                let hue = colorful ? 0.33 - min(Double(life.ages[i]), 40) / 40 * 0.33 : 0.33
                                ctx.fill(Path(rect), with: .color(Color(hue: hue, saturation: 0.8, brightness: 1)))
                            }
                        }
                    }
                    .frame(width: cell * CGFloat(life.cols), height: cell * CGFloat(life.rows))
                    .background(Color(white: 0.08))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { g in
                                let r = Int(g.location.y / cell), c = Int(g.location.x / cell)
                                guard r >= 0, r < life.rows, c >= 0, c < life.cols else { return }
                                if drawValue == nil { drawValue = !life.cells[r * life.cols + c] }
                                life.toggle(r, c, to: drawValue ?? true)
                            }
                            .onEnded { _ in drawValue = nil }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                HStack(spacing: 16) {
                    Button {
                        running.toggle()
                    } label: {
                        Image(systemName: running ? "pause.fill" : "play.fill")
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        life.step()
                    } label: {
                        Image(systemName: "forward.frame.fill").frame(width: 30, height: 44)
                    }
                    .buttonStyle(.bordered)
                    .disabled(running)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("速度 \(Int(speed)) 世代/秒").font(.caption)
                        Slider(value: $speed, in: 1...30)
                    }
                }
            }
            .padding()
            .navigationTitle("ライフゲーム")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(Pattern.all) { p in
                            Button(p.name) { life.place(p) }
                        }
                    } label: {
                        Label("パターン", systemImage: "square.grid.3x3.square")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Toggle("端をつなげる (トーラス)", isOn: $life.wrap)
                        Toggle("年齢で色分け", isOn: $colorful)
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    Button { life.randomize() } label: { Image(systemName: "dice") }
                    Button { running = false; life.clear() } label: { Image(systemName: "trash") }
                }
            }
            .task(id: running) {
                while running && !Task.isCancelled {
                    life.step()
                    try? await Task.sleep(for: .seconds(1 / speed))
                }
            }
            .onAppear { life.place(Pattern.all[6]) }
        }
    }
}
