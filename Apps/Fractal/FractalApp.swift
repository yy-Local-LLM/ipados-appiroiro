import SwiftUI

@main
struct FractalApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

enum FractalKind: String, CaseIterable, Identifiable {
    case mandelbrot = "マンデルブロ集合"
    case julia = "ジュリア集合"
    case burningShip = "バーニングシップ"
    var id: String { rawValue }
}

enum ColorScheme2: String, CaseIterable, Identifiable {
    case fire = "ファイア", ocean = "オーシャン", rainbow = "レインボー", mono = "モノクロ"
    var id: String { rawValue }

    func rgb(_ t: Double) -> (UInt8, UInt8, UInt8) {
        func c(_ v: Double) -> UInt8 { UInt8(max(0, min(255, v * 255))) }
        switch self {
        case .fire:
            return (c(t * 3), c(t * 3 - 1), c(t * 3 - 2))
        case .ocean:
            return (c(t * t), c(t), c(0.3 + t * 0.7))
        case .rainbow:
            let h = t * 6
            return (c(0.5 + 0.5 * cos(h)), c(0.5 + 0.5 * cos(h - 2.094)), c(0.5 + 0.5 * cos(h + 2.094)))
        case .mono:
            return (c(t), c(t), c(t))
        }
    }
}

struct Viewport: Equatable {
    var centerX: Double
    var centerY: Double
    var scale: Double // 1ピクセルあたりの複素平面上の幅
}

enum Renderer {
    static func render(kind: FractalKind, viewport: Viewport, width: Int, height: Int,
                       maxIter: Int, palette: ColorScheme2, juliaC: (Double, Double)) -> CGImage? {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rows = Array(0..<height)
        pixels.withUnsafeMutableBufferPointer { buffer in
            let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: rows.count) { y in
                let ci0 = viewport.centerY + (Double(y) - Double(height) / 2) * viewport.scale
                for x in 0..<width {
                    let cr0 = viewport.centerX + (Double(x) - Double(width) / 2) * viewport.scale
                    var zr: Double, zi: Double, cr: Double, ci: Double
                    switch kind {
                    case .mandelbrot, .burningShip:
                        zr = 0; zi = 0; cr = cr0; ci = ci0
                    case .julia:
                        zr = cr0; zi = ci0; cr = juliaC.0; ci = juliaC.1
                    }
                    var i = 0
                    while i < maxIter && zr * zr + zi * zi < 16 {
                        if kind == .burningShip {
                            zr = abs(zr)
                            zi = abs(zi)
                        }
                        let t = zr * zr - zi * zi + cr
                        zi = 2 * zr * zi + ci
                        zr = t
                        i += 1
                    }
                    let offset = (y * width + x) * 4
                    if i >= maxIter {
                        base[offset] = 0; base[offset + 1] = 0; base[offset + 2] = 0
                    } else {
                        // スムーズカラーリング
                        let logZn = log(zr * zr + zi * zi) / 2
                        let nu = log(logZn / log(2)) / log(2)
                        let smooth = (Double(i) + 1 - nu) / Double(maxIter)
                        let (r, g, b) = palette.rgb(pow(max(0, smooth), 0.5))
                        base[offset] = r; base[offset + 1] = g; base[offset + 2] = b
                    }
                    base[offset + 3] = 255
                }
            }
        }
        let data = Data(pixels) as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

struct ContentView: View {
    @State private var kind: FractalKind = .mandelbrot
    @State private var palette: ColorScheme2 = .fire
    @State private var viewport = Viewport(centerX: -0.6, centerY: 0, scale: 0.006)
    @State private var image: CGImage?
    @State private var maxIter = 300.0
    @State private var juliaR = -0.8
    @State private var juliaI = 0.156
    @State private var dragOffset: CGSize = .zero
    @State private var pinch: CGFloat = 1
    @State private var renderSize: CGSize = .zero
    @State private var rendering = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GeometryReader { geo in
                    ZStack {
                        if let image {
                            Image(decorative: image, scale: 1)
                                .resizable()
                                .interpolation(.medium)
                                .offset(dragOffset)
                                .scaleEffect(pinch)
                        }
                        if rendering {
                            ProgressView().padding().background(.ultraThinMaterial, in: Circle())
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { dragOffset = $0.translation }
                            .onEnded { g in
                                // viewport.scale は画面1ポイントあたりの複素平面上の幅
                                viewport.centerX -= Double(g.translation.width) * viewport.scale
                                viewport.centerY -= Double(g.translation.height) * viewport.scale
                                dragOffset = .zero
                            }
                            .simultaneously(with:
                                MagnifyGesture()
                                    .onChanged { pinch = $0.magnification }
                                    .onEnded { g in
                                        viewport.scale /= Double(g.magnification)
                                        pinch = 1
                                    }
                            )
                    )
                    .onTapGesture(count: 2) {
                        withAnimation { viewport.scale /= 2 }
                    }
                    .onAppear { renderSize = geo.size }
                    .onChange(of: geo.size) { _, s in renderSize = s }
                }
                controls
            }
            .navigationTitle(kind.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("リセット") { resetView() }
                    if let image {
                        let ui = UIImage(cgImage: image)
                        ShareLink(item: Image(uiImage: ui), preview: SharePreview(kind.rawValue, image: Image(uiImage: ui)))
                    }
                }
            }
            .task(id: RenderKey(kind: kind, palette: palette, viewport: viewport, maxIter: Int(maxIter),
                                juliaR: juliaR, juliaI: juliaI, size: renderSize)) {
                await rerender()
            }
        }
    }

    private struct RenderKey: Equatable {
        let kind: FractalKind
        let palette: ColorScheme2
        let viewport: Viewport
        let maxIter: Int
        let juliaR: Double
        let juliaI: Double
        let size: CGSize
    }

    /// 画面1ポイントあたりのレンダリングピクセル数の逆数 (高速化のため解像度を抑える)
    private func renderScale(_ size: CGSize) -> CGFloat {
        max(1, max(size.width, size.height) / 900)
    }

    private func rerender() async {
        guard renderSize.width > 0 else { return }
        let s = renderScale(renderSize)
        let w = Int(renderSize.width / s), h = Int(renderSize.height / s)
        var vp = viewport
        vp.scale *= Double(s)
        rendering = true
        let k = kind, p = palette, it = Int(maxIter), jc = (juliaR, juliaI)
        let result = await Task.detached(priority: .userInitiated) {
            Renderer.render(kind: k, viewport: vp, width: w, height: h, maxIter: it, palette: p, juliaC: jc)
        }.value
        if !Task.isCancelled {
            image = result
            rendering = false
        }
    }

    private func resetView() {
        switch kind {
        case .mandelbrot: viewport = Viewport(centerX: -0.6, centerY: 0, scale: 0.006)
        case .julia: viewport = Viewport(centerX: 0, centerY: 0, scale: 0.006)
        case .burningShip: viewport = Viewport(centerX: -0.45, centerY: -0.5, scale: 0.006)
        }
    }

    private var controls: some View {
        VStack(spacing: 8) {
            Picker("種類", selection: $kind) {
                ForEach(FractalKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: kind) { _, _ in resetView() }
            HStack {
                Picker("配色", selection: $palette) {
                    ForEach(ColorScheme2.allCases) { Text($0.rawValue).tag($0) }
                }
                Text("反復 \(Int(maxIter))").font(.caption).monospacedDigit()
                Slider(value: $maxIter, in: 50...2000, step: 50)
            }
            if kind == .julia {
                HStack {
                    Text("c = \(juliaR, specifier: "%.3f") + \(juliaI, specifier: "%.3f")i").font(.caption.monospaced())
                    Slider(value: $juliaR, in: -1.5...1.5)
                    Slider(value: $juliaI, in: -1.5...1.5)
                }
            }
            Text("ドラッグで移動・ピンチで拡大・ダブルタップで2倍ズーム ・ 倍率 ×\(String(format: "%.0f", 0.006 / viewport.scale))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.bar)
    }
}
