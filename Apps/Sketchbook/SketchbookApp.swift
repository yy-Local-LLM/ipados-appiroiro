import SwiftUI
import SwiftData
import PencilKit

@main
struct SketchbookApp: App {
    var body: some Scene {
        WindowGroup {
            GalleryView()
        }
        .modelContainer(for: Sketch.self)
    }
}

@Model
final class Sketch {
    var title: String
    var drawingData: Data
    var thumbnail: Data?
    var createdAt: Date
    var updatedAt: Date

    init(title: String) {
        self.title = title
        self.drawingData = PKDrawing().dataRepresentation()
        self.createdAt = .now
        self.updatedAt = .now
    }

    var drawing: PKDrawing {
        (try? PKDrawing(data: drawingData)) ?? PKDrawing()
    }
}

struct GalleryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Sketch.updatedAt, order: .reverse) private var sketches: [Sketch]
    @State private var path: [Sketch] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 16) {
                    Button {
                        let s = Sketch(title: "スケッチ \(sketches.count + 1)")
                        context.insert(s)
                        path.append(s)
                    } label: {
                        VStack {
                            Image(systemName: "plus").font(.largeTitle)
                            Text("新規作成")
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 180)
                        .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8])).foregroundStyle(.tint))
                    }
                    .buttonStyle(.plain)

                    ForEach(sketches) { sketch in
                        NavigationLink(value: sketch) {
                            VStack(alignment: .leading, spacing: 6) {
                                Group {
                                    if let data = sketch.thumbnail, let ui = UIImage(data: data) {
                                        Image(uiImage: ui).resizable().scaledToFit()
                                    } else {
                                        Image(systemName: "scribble").font(.largeTitle).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 150)
                                .background(.white, in: RoundedRectangle(cornerRadius: 16))
                                .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
                                Text(sketch.title).font(.subheadline.bold()).lineLimit(1)
                                Text(sketch.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("削除", systemImage: "trash", role: .destructive) { context.delete(sketch) }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("スケッチブック")
            .navigationDestination(for: Sketch.self) { CanvasScreen(sketch: $0) }
        }
    }
}

struct CanvasScreen: View {
    @Bindable var sketch: Sketch
    @State private var canvas = PKCanvasView()
    @State private var fingerDrawing = true
    @State private var exportImage: UIImage?

    var body: some View {
        PencilCanvas(canvas: canvas, initial: sketch.drawing, fingerDrawing: fingerDrawing) { drawing in
            sketch.drawingData = drawing.dataRepresentation()
            sketch.updatedAt = .now
        }
        .ignoresSafeArea(edges: .bottom)
        .background(Color.white)
        .navigationTitle($sketch.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { canvas.undoManager?.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                Button { canvas.undoManager?.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                Toggle(isOn: $fingerDrawing) { Image(systemName: "hand.draw") }
                if let exportImage {
                    ShareLink(item: Image(uiImage: exportImage), preview: SharePreview(sketch.title, image: Image(uiImage: exportImage)))
                }
                Menu {
                    Button("すべて消去", systemImage: "trash", role: .destructive) {
                        canvas.drawing = PKDrawing()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .onAppear { refreshExport() }
        .onDisappear { saveThumbnail() }
        .onChange(of: sketch.drawingData) { _, _ in refreshExport() }
    }

    private func render(scale: CGFloat) -> UIImage? {
        let drawing = canvas.drawing
        guard !drawing.bounds.isEmpty else { return nil }
        let rect = drawing.bounds.insetBy(dx: -20, dy: -20)
        let img = drawing.image(from: rect, scale: scale)
        let renderer = UIGraphicsImageRenderer(size: rect.size, format: {
            let f = UIGraphicsImageRendererFormat()
            f.scale = scale
            return f
        }())
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: rect.size))
            img.draw(at: .zero)
        }
    }

    private func refreshExport() {
        exportImage = render(scale: 2)
    }

    private func saveThumbnail() {
        sketch.drawingData = canvas.drawing.dataRepresentation()
        sketch.thumbnail = render(scale: 0.5)?.pngData()
    }
}

struct PencilCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    let initial: PKDrawing
    let fingerDrawing: Bool
    let onChange: (PKDrawing) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.drawing = initial
        canvas.delegate = context.coordinator
        canvas.backgroundColor = .white
        canvas.isOpaque = true
        canvas.alwaysBounceVertical = true
        canvas.contentSize = CGSize(width: 3000, height: 3000)
        canvas.drawingPolicy = fingerDrawing ? .anyInput : .pencilOnly
        canvas.tool = PKInkingTool(.pen, color: .black, width: 4)

        let picker = context.coordinator.toolPicker
        picker.addObserver(canvas)
        picker.setVisible(true, forFirstResponder: canvas)
        DispatchQueue.main.async { canvas.becomeFirstResponder() }
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        uiView.drawingPolicy = fingerDrawing ? .anyInput : .pencilOnly
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let toolPicker = PKToolPicker()
        let onChange: (PKDrawing) -> Void
        private var pending: DispatchWorkItem?

        init(onChange: @escaping (PKDrawing) -> Void) {
            self.onChange = onChange
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            // 連続した描画中は保存を間引く
            pending?.cancel()
            let drawing = canvasView.drawing
            let work = DispatchWorkItem { [onChange] in onChange(drawing) }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
        }
    }
}
