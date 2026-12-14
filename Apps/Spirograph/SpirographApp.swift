import SwiftUI

@main
struct SpirographApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

enum CurveKind: String, CaseIterable, Identifiable {
    case hypotrochoid = "内サイクロイド"
    case epitrochoid = "外サイクロイド"
    case rose = "バラ曲線"
    case lissajous = "リサージュ"
    var id: String { rawValue }
}

struct CurveParams: Equatable {
    var kind: CurveKind = .hypotrochoid
    var R: Double = 5
    var r: Double = 3
    var d: Double = 5
    var a: Double = 3
    var b: Double = 4
    var delta: Double = .pi / 2

    /// 曲線が閉じるまでの角度
    var period: Double {
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        switch kind {
        case .hypotrochoid, .epitrochoid:
            let ri = max(1, Int(r.rounded())), Ri = max(1, Int(R.rounded()))
            return 2 * .pi * Double(ri / gcd(ri, Ri))
        case .rose:
            return 2 * .pi * max(1, d.rounded())
        case .lissajous:
            return 2 * .pi
        }
    }

    func point(_ t: Double) -> CGPoint {
        switch kind {
        case .hypotrochoid:
            return CGPoint(x: (R - r) * cos(t) + d * cos((R - r) / r * t),
                           y: (R - r) * sin(t) - d * sin((R - r) / r * t))
        case .epitrochoid:
            return CGPoint(x: (R + r) * cos(t) - d * cos((R + r) / r * t),
                           y: (R + r) * sin(t) - d * sin((R + r) / r * t))
        case .rose:
            let k = R / max(d, 1)
            return CGPoint(x: cos(k * t) * cos(t), y: cos(k * t) * sin(t))
        case .lissajous:
            return CGPoint(x: sin(a * t + delta), y: sin(b * t))
        }
    }
}

struct ContentView: View {
    @State private var params = CurveParams()
    @State private var progress = 1.0
    @State private var lineWidth = 1.5
    @State private var hueShift = 0.0
    @State private var animating = false
    @State private var rainbow = true
    @State private var exported: UIImage?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CurveCanvas(params: params, progress: progress, lineWidth: lineWidth, hueShift: hueShift, rainbow: rainbow)
                    .aspectRatio(1, contentMode: .fit)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
                controls
            }
            .navigationTitle("スピログラフ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        randomize()
                    } label: {
                        Image(systemName: "dice")
                    }
                    Button {
                        draw()
                    } label: {
                        Image(systemName: "play.fill")
                    }
                    .disabled(animating)
                    if let exported {
                        ShareLink(item: Image(uiImage: exported), preview: SharePreview("スピログラフ", image: Image(uiImage: exported)))
                    }
                }
            }
            .onAppear(perform: export)
            .onChange(of: params) { _, _ in export() }
        }
    }

    private var controls: some View {
        ScrollView {
            VStack(spacing: 10) {
                Picker("種類", selection: $params.kind) {
                    ForEach(CurveKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                switch params.kind {
                case .hypotrochoid, .epitrochoid:
                    slider("大円 R", $params.R, 1...20, step: 1)
                    slider("小円 r", $params.r, 1...20, step: 1)
                    slider("ペン位置 d", $params.d, 0...20, step: 0.5)
                case .rose:
                    slider("分子 n", $params.R, 1...12, step: 1)
                    slider("分母 d", $params.d, 1...12, step: 1)
                case .lissajous:
                    slider("周波数 a", $params.a, 1...12, step: 1)
                    slider("周波数 b", $params.b, 1...12, step: 1)
                    slider("位相 δ", $params.delta, 0...Double.pi, step: 0.01)
                }
                slider("線の太さ", $lineWidth, 0.5...6, step: 0.5)
                slider("色相", $hueShift, 0...1, step: 0.01)
                Toggle("レインボー", isOn: $rainbow)
            }
            .padding()
        }
        .frame(maxHeight: 300)
        .background(.bar)
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, step: Double) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 80, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text(String(format: step < 1 ? "%.2f" : "%.0f", value.wrappedValue))
                .font(.caption.monospacedDigit())
                .frame(width: 40, alignment: .trailing)
        }
    }

    private func randomize() {
        withAnimation {
            params.R = Double(Int.random(in: 3...15))
            params.r = Double(Int.random(in: 1...12))
            params.d = Double(Int.random(in: 1...15))
            params.a = Double(Int.random(in: 1...9))
            params.b = Double(Int.random(in: 1...9))
            params.delta = Double.random(in: 0...Double.pi)
            hueShift = Double.random(in: 0...1)
        }
    }

    private func draw() {
        animating = true
        progress = 0
        Task { @MainActor in
            let steps = 120
            for i in 1...steps {
                progress = Double(i) / Double(steps)
                try? await Task.sleep(for: .milliseconds(25))
            }
            animating = false
        }
    }

    private func export() {
        let renderer = ImageRenderer(content:
            CurveCanvas(params: params, progress: 1, lineWidth: lineWidth * 2, hueShift: hueShift, rainbow: rainbow)
                .frame(width: 1200, height: 1200)
                .background(Color.black)
        )
        renderer.scale = 1
        exported = renderer.uiImage
    }
}

struct CurveCanvas: View {
    let params: CurveParams
    let progress: Double
    let lineWidth: Double
    let hueShift: Double
    let rainbow: Bool

    var body: some View {
        Canvas { ctx, size in
            let steps = 3000
            let period = params.period
            let points = (0...steps).map { params.point(Double($0) / Double(steps) * period) }
            let maxR = points.map { max(abs($0.x), abs($0.y)) }.max() ?? 1
            let scale = min(size.width, size.height) / 2 / max(maxR, 0.0001) * 0.92
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let visible = Int(Double(steps) * progress)
            guard visible > 1 else { return }
            let segments = 60
            for s in 0..<segments {
                let start = s * visible / segments
                let end = min(visible, (s + 1) * visible / segments + 1)
                guard end > start + 1 else { continue }
                var path = Path()
                path.move(to: CGPoint(x: c.x + points[start].x * scale, y: c.y + points[start].y * scale))
                for i in (start + 1)..<end {
                    path.addLine(to: CGPoint(x: c.x + points[i].x * scale, y: c.y + points[i].y * scale))
                }
                let hue = rainbow ? (hueShift + Double(s) / Double(segments)).truncatingRemainder(dividingBy: 1) : hueShift
                ctx.stroke(path, with: .color(Color(hue: hue, saturation: 0.8, brightness: 1)), lineWidth: lineWidth)
            }
        }
    }
}
