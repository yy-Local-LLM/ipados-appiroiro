import SwiftUI

struct ContentView: View {
    @State private var base = HSB(h: 0.58, s: 0.7, b: 0.9)
    @State private var harmony: Harmony = .analogous
    @State private var hexInput = ""
    @State private var copied: String?
    @AppStorage("palettes") private var palettesData = Data()

    private var palettes: [Palette] {
        (try? JSONDecoder().decode([Palette].self, from: palettesData)) ?? []
    }

    private var pickerBinding: Binding<Color> {
        Binding(get: { base.color }, set: { base = HSB($0) })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    hero
                    sliders
                    harmonySection
                    contrastSection
                    savedSection
                }
                .padding()
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("ColorLab")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        base = HSB(h: .random(in: 0...1), s: .random(in: 0.4...1), b: .random(in: 0.5...1))
                    } label: {
                        Label("ランダム", systemImage: "shuffle")
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if let copied {
                    Text("\(copied) をコピーしました")
                        .padding()
                        .background(.thinMaterial, in: Capsule())
                        .padding(.bottom, 30)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 28)
                .fill(base.color.gradient)
                .frame(height: 200)
            VStack(alignment: .leading, spacing: 4) {
                Text(base.hex).font(.system(size: 40, weight: .bold, design: .monospaced))
                let c = base.rgb
                Text("RGB(\(c.r), \(c.g), \(c.b))  HSB(\(Int(base.h * 360))°, \(Int(base.s * 100))%, \(Int(base.b * 100))%)")
                    .font(.caption.monospaced())
            }
            .foregroundStyle(base.textColor)
            .padding(24)
        }
        .onTapGesture { copy(base.hex) }
        .overlay(alignment: .topTrailing) {
            ColorPicker("", selection: pickerBinding, supportsOpacity: false)
                .labelsHidden()
                .padding()
        }
    }

    private var sliders: some View {
        VStack(spacing: 12) {
            GradientSlider(title: "色相", value: $base.h,
                           colors: stride(from: 0.0, through: 1.0, by: 0.1).map { Color(hue: $0, saturation: base.s, brightness: base.b) })
            GradientSlider(title: "彩度", value: $base.s,
                           colors: [Color(hue: base.h, saturation: 0, brightness: base.b), Color(hue: base.h, saturation: 1, brightness: base.b)])
            GradientSlider(title: "明度", value: $base.b,
                           colors: [.black, Color(hue: base.h, saturation: base.s, brightness: 1)])
            HStack {
                TextField("#RRGGBB", text: $hexInput)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .font(.body.monospaced())
                Button("適用") {
                    if let c = HSB.fromHex(hexInput) { base = c }
                }
                .buttonStyle(.bordered)
                .disabled(HSB.fromHex(hexInput) == nil)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var harmonySection: some View {
        let colors = harmony.colors(from: base)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("配色").font(.headline)
                Spacer()
                Picker("配色ルール", selection: $harmony) {
                    ForEach(Harmony.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            HStack(spacing: 0) {
                ForEach(colors, id: \.self) { c in
                    Rectangle()
                        .fill(c.color)
                        .frame(height: 110)
                        .overlay(alignment: .bottom) {
                            Text(c.hex)
                                .font(.caption2.monospaced().bold())
                                .foregroundStyle(c.textColor)
                                .padding(.bottom, 8)
                        }
                        .onTapGesture { copy(c.hex) }
                        .contextMenu {
                            Button("ベースにする") { base = c }
                            Button("HEXをコピー") { copy(c.hex) }
                        }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            HStack {
                Button("パレットを保存", systemImage: "square.and.arrow.down") {
                    var list = palettes
                    list.insert(Palette(name: "\(harmony.rawValue) \(base.hex)", colors: colors), at: 0)
                    palettesData = (try? JSONEncoder().encode(list)) ?? Data()
                }
                Spacer()
                ShareLink(item: colors.map(\.hex).joined(separator: ", "))
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var contrastSection: some View {
        let white = HSB(h: 0, s: 0, b: 1)
        let black = HSB(h: 0, s: 0, b: 0)
        return VStack(alignment: .leading, spacing: 12) {
            Text("コントラスト (WCAG)").font(.headline)
            HStack(spacing: 12) {
                contrastCard(fg: white, bg: base, label: "白文字")
                contrastCard(fg: black, bg: base, label: "黒文字")
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private func contrastCard(fg: HSB, bg: HSB, label: String) -> some View {
        let ratio = fg.contrast(with: bg)
        let grade = ratio >= 7 ? "AAA" : ratio >= 4.5 ? "AA" : ratio >= 3 ? "AA Large" : "NG"
        return VStack(spacing: 6) {
            Text("Aa あア").font(.title.bold())
            Text(label).font(.caption)
            Text(String(format: "%.2f : 1  %@", ratio, grade)).font(.caption.monospaced().bold())
        }
        .foregroundStyle(fg.color)
        .frame(maxWidth: .infinity)
        .padding()
        .background(bg.color, in: RoundedRectangle(cornerRadius: 14))
    }

    private var savedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("保存したパレット").font(.headline)
            if palettes.isEmpty {
                Text("まだないよ").foregroundStyle(.secondary)
            }
            ForEach(palettes) { p in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(p.name).font(.subheadline)
                        Spacer()
                        Button(role: .destructive) {
                            let list = palettes.filter { $0.id != p.id }
                            palettesData = (try? JSONEncoder().encode(list)) ?? Data()
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                    HStack(spacing: 0) {
                        ForEach(p.colors, id: \.self) { c in
                            Rectangle().fill(c.color).frame(height: 36)
                                .onTapGesture { base = c }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        withAnimation { copied = text }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation { copied = nil }
        }
    }
}

struct GradientSlider: View {
    let title: String
    @Binding var value: Double
    let colors: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.bold())
                Spacer()
                Text("\(Int(value * 100))").font(.caption.monospacedDigit())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    Circle()
                        .fill(.white)
                        .shadow(radius: 2)
                        .frame(width: 28, height: 28)
                        .offset(x: (geo.size.width - 28) * value)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                    value = min(max((g.location.x - 14) / (geo.size.width - 28), 0), 1)
                })
            }
            .frame(height: 28)
        }
    }
}
