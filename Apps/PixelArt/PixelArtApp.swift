import SwiftUI

@main
struct PixelArtApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

enum Tool: String, CaseIterable, Identifiable {
    case pen = "ペン", eraser = "消しゴム", fill = "塗りつぶし", picker = "スポイト"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .pen: "pencil"
        case .eraser: "eraser"
        case .fill: "drop.fill"
        case .picker: "eyedropper"
        }
    }
}

enum Mirror: String, CaseIterable, Identifiable {
    case none = "なし", horizontal = "左右", vertical = "上下", both = "4方向"
    var id: String { rawValue }
}

/// 0xRRGGBBAA を保持 (0 = 透明)
typealias PixelColor = UInt32

/// 0...1 の色成分を 0...255 に変換。
/// UInt32 の extension 内では min/max が UInt32.min/.max として解釈されるため、外に定義している。
private func channelByte(_ v: CGFloat) -> UInt32 {
    UInt32(Swift.max(0, Swift.min(255, (v * 255).rounded())))
}

extension PixelColor {
    var color: Color {
        Color(red: Double((self >> 24) & 0xFF) / 255, green: Double((self >> 16) & 0xFF) / 255,
              blue: Double((self >> 8) & 0xFF) / 255, opacity: Double(self & 0xFF) / 255)
    }

    init(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = channelByte(r), gi = channelByte(g), bi = channelByte(b), ai = channelByte(a)
        self = (ri << 24) | (gi << 16) | (bi << 8) | ai
    }
}

let defaultPalette: [PixelColor] = [
    0x000000FF, 0xFFFFFFFF, 0x7F7F7FFF, 0xC3C3C3FF, 0x880015FF, 0xED1C24FF, 0xFF7F27FF, 0xFFF200FF,
    0x22B14CFF, 0xB5E61DFF, 0x00A2E8FF, 0x99D9EAFF, 0x3F48CCFF, 0x7092BEFF, 0xA349A4FF, 0xFFAEC9FF,
]

struct ContentView: View {
    @AppStorage("pixels") private var savedPixels = Data()
    @AppStorage("gridSize") private var size = 16
    @State private var pixels: [PixelColor] = []
    @State private var current: PixelColor = 0x000000FF
    @State private var tool: Tool = .pen
    @State private var mirror: Mirror = .none
    @State private var showGrid = true
    @State private var undoStack: [[PixelColor]] = []
    @State private var redoStack: [[PixelColor]] = []
    @State private var strokeActive = false
    @State private var customColor = Color.pink
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationStack {
            Group {
                if sizeClass == .regular {
                    HStack(spacing: 24) {
                        toolPanel.frame(width: 240)
                        canvas
                    }
                } else {
                    VStack(spacing: 16) {
                        canvas
                        toolPanel
                    }
                }
            }
            .padding()
            .navigationTitle("ドット絵")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { undo() } label: { Image(systemName: "arrow.uturn.backward") }.disabled(undoStack.isEmpty)
                    Button { redo() } label: { Image(systemName: "arrow.uturn.forward") }.disabled(redoStack.isEmpty)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let image = exportImage(scale: 16) {
                        ShareLink(item: Image(uiImage: image), preview: SharePreview("ドット絵", image: Image(uiImage: image)))
                    }
                    Menu {
                        ForEach([8, 16, 24, 32, 48, 64], id: \.self) { s in
                            Button("\(s)×\(s) で新規作成") { newCanvas(s) }
                        }
                        Divider()
                        Button("全消去", role: .destructive) { commit(); pixels = Array(repeating: 0, count: size * size) }
                    } label: {
                        Image(systemName: "square.grid.3x3")
                    }
                }
            }
            .onAppear(perform: load)
            .onChange(of: pixels) { _, p in
                savedPixels = p.withUnsafeBufferPointer { Data(buffer: $0) }
            }
        }
    }

    private var canvas: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cell = side / CGFloat(size)
            ZStack {
                Checkerboard(count: size).fill(Color.gray.opacity(0.15))
                Canvas { ctx, _ in
                    for i in pixels.indices where pixels[i] != 0 {
                        let rect = CGRect(x: CGFloat(i % size) * cell, y: CGFloat(i / size) * cell, width: cell + 0.5, height: cell + 0.5)
                        ctx.fill(Path(rect), with: .color(pixels[i].color))
                    }
                    if showGrid {
                        var grid = Path()
                        for k in 0...size {
                            let p = CGFloat(k) * cell
                            grid.move(to: CGPoint(x: p, y: 0)); grid.addLine(to: CGPoint(x: p, y: side))
                            grid.move(to: CGPoint(x: 0, y: p)); grid.addLine(to: CGPoint(x: side, y: p))
                        }
                        ctx.stroke(grid, with: .color(.gray.opacity(0.35)), lineWidth: 0.5)
                    }
                    if mirror == .horizontal || mirror == .both {
                        var m = Path(); m.move(to: CGPoint(x: side / 2, y: 0)); m.addLine(to: CGPoint(x: side / 2, y: side))
                        ctx.stroke(m, with: .color(.red.opacity(0.5)), lineWidth: 1)
                    }
                    if mirror == .vertical || mirror == .both {
                        var m = Path(); m.move(to: CGPoint(x: 0, y: side / 2)); m.addLine(to: CGPoint(x: side, y: side / 2))
                        ctx.stroke(m, with: .color(.red.opacity(0.5)), lineWidth: 1)
                    }
                }
            }
            .frame(width: side, height: side)
            .border(Color.secondary)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let c = Int(g.location.x / cell), r = Int(g.location.y / cell)
                        guard r >= 0, r < size, c >= 0, c < size else { return }
                        if !strokeActive {
                            strokeActive = true
                            if tool != .picker { commit() }
                        }
                        apply(r, c)
                    }
                    .onEnded { _ in strokeActive = false }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var toolPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("ツール", selection: $tool) {
                ForEach(Tool.allCases) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack {
                Text("ミラー").font(.caption)
                Picker("ミラー", selection: $mirror) {
                    ForEach(Mirror.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                ForEach(defaultPalette, id: \.self) { c in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(c.color)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(current == c ? Color.accentColor : Color.gray.opacity(0.4),
                                                                          lineWidth: current == c ? 3 : 1))
                        .onTapGesture {
                            current = c
                            if tool == .eraser || tool == .picker { tool = .pen }
                        }
                }
            }
            HStack {
                ColorPicker("カスタム色", selection: $customColor)
                    .onChange(of: customColor) { _, c in
                        current = PixelColor(c)
                        if tool == .eraser || tool == .picker { tool = .pen }
                    }
                RoundedRectangle(cornerRadius: 6).fill(current.color).frame(width: 36, height: 36)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray))
            }
            Toggle("グリッド表示", isOn: $showGrid)
        }
    }

    private func apply(_ r: Int, _ c: Int) {
        switch tool {
        case .pen: paint(r, c, current)
        case .eraser: paint(r, c, 0)
        case .picker:
            if pixels[r * size + c] != 0 {
                current = pixels[r * size + c]
                tool = .pen
            }
        case .fill:
            guard !strokeActiveFilled(r, c) else { return }
            for (rr, cc) in mirrored(r, c) { floodFill(rr, cc, with: current) }
        }
    }

    /// 塗りつぶしは同じ色に対して何度も実行しない
    private func strokeActiveFilled(_ r: Int, _ c: Int) -> Bool { pixels[r * size + c] == current }

    private func mirrored(_ r: Int, _ c: Int) -> [(Int, Int)] {
        var points = [(r, c)]
        if mirror == .horizontal || mirror == .both { points.append((r, size - 1 - c)) }
        if mirror == .vertical || mirror == .both { points.append((size - 1 - r, c)) }
        if mirror == .both { points.append((size - 1 - r, size - 1 - c)) }
        return points
    }

    private func paint(_ r: Int, _ c: Int, _ color: PixelColor) {
        for (rr, cc) in mirrored(r, c) { pixels[rr * size + cc] = color }
    }

    private func floodFill(_ r: Int, _ c: Int, with color: PixelColor) {
        let target = pixels[r * size + c]
        guard target != color else { return }
        var stack = [(r, c)]
        while let point = stack.popLast() {
            let (cr, cc) = point
            guard cr >= 0, cr < size, cc >= 0, cc < size, pixels[cr * size + cc] == target else { continue }
            pixels[cr * size + cc] = color
            stack.append(contentsOf: [(cr + 1, cc), (cr - 1, cc), (cr, cc + 1), (cr, cc - 1)])
        }
    }

    private func commit() {
        undoStack.append(pixels)
        if undoStack.count > 50 { undoStack.removeFirst() }
        redoStack = []
    }

    private func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append(pixels)
        pixels = last
    }

    private func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(pixels)
        pixels = next
    }

    private func newCanvas(_ s: Int) {
        commit()
        size = s
        pixels = Array(repeating: 0, count: s * s)
        undoStack = []
    }

    private func load() {
        let count = savedPixels.count / MemoryLayout<PixelColor>.size
        if count == size * size {
            pixels = savedPixels.withUnsafeBytes { Array($0.bindMemory(to: PixelColor.self)) }
        } else {
            pixels = Array(repeating: 0, count: size * size)
        }
    }

    private func exportImage(scale: Int) -> UIImage? {
        guard pixels.contains(where: { $0 != 0 }) else { return nil }
        let px = CGFloat(scale)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: CGFloat(size) * px, height: CGFloat(size) * px))
        return renderer.image { ctx in
            for i in pixels.indices where pixels[i] != 0 {
                UIColor(pixels[i].color).setFill()
                ctx.fill(CGRect(x: CGFloat(i % size) * px, y: CGFloat(i / size) * px, width: px, height: px))
            }
        }
    }
}

struct Checkerboard: Shape {
    let count: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let cell = rect.width / CGFloat(count * 2)
        for r in 0..<(count * 2) {
            for c in 0..<(count * 2) where (r + c) % 2 == 0 {
                p.addRect(CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell))
            }
        }
        return p
    }
}
