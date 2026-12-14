import SwiftUI
import PhotosUI

@main
struct SlidePuzzleApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

@Observable
final class Puzzle {
    var n: Int
    /// tiles[位置] = タイル番号 (0 = 空き)
    var tiles: [Int]
    var moves = 0
    var startDate: Date?
    var solvedDate: Date?

    init(n: Int = 4) {
        self.n = n
        self.tiles = Array(1..<(n * n)) + [0]
    }

    var isSolved: Bool { tiles == Array(1..<(n * n)) + [0] }

    func reset(n: Int) {
        self.n = n
        tiles = Array(1..<(n * n)) + [0]
        shuffle()
    }

    /// 空きマスを合法手でランダムに動かす → 必ず解ける配置になる
    func shuffle() {
        var blank = tiles.firstIndex(of: 0)!
        var previous = -1
        for _ in 0..<(n * n * 40) {
            let options = neighbors(of: blank).filter { $0 != previous }
            let next = options.randomElement()!
            tiles.swapAt(blank, next)
            previous = blank
            blank = next
        }
        moves = 0
        startDate = nil
        solvedDate = nil
        if isSolved { shuffle() }
    }

    func neighbors(of i: Int) -> [Int] {
        let r = i / n, c = i % n
        var result: [Int] = []
        if r > 0 { result.append(i - n) }
        if r < n - 1 { result.append(i + n) }
        if c > 0 { result.append(i - 1) }
        if c < n - 1 { result.append(i + 1) }
        return result
    }

    /// 同じ行・列ならまとめてスライド
    func tap(position i: Int) {
        guard solvedDate == nil else { return }
        let blank = tiles.firstIndex(of: 0)!
        let (br, bc, r, c) = (blank / n, blank % n, i / n, i % n)
        var current = blank
        if br == r && bc != c {
            let step = c > bc ? 1 : -1
            while current != i {
                tiles.swapAt(current, current + step)
                current += step
            }
        } else if bc == c && br != r {
            let step = r > br ? n : -n
            while current != i {
                tiles.swapAt(current, current + step)
                current += step
            }
        } else {
            return
        }
        if startDate == nil { startDate = .now }
        moves += 1
        if isSolved { solvedDate = .now }
    }
}

struct ContentView: View {
    @State private var puzzle = Puzzle()
    @State private var size = 4
    @State private var photoItem: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var showNumbers = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                HStack {
                    Label("\(puzzle.moves)手", systemImage: "hand.tap")
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let t = puzzle.startDate.map { Int((puzzle.solvedDate ?? ctx.date).timeIntervalSince($0)) } ?? 0
                        Label(String(format: "%d:%02d", t / 60, t % 60), systemImage: "timer")
                            .monospacedDigit()
                    }
                }
                .font(.headline)

                board

                if puzzle.solvedDate != nil {
                    Text("🎉 完成！ \(puzzle.moves)手").font(.title.bold())
                }

                Picker("サイズ", selection: $size) {
                    ForEach(3...6, id: \.self) { Text("\($0)×\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .padding()
            .frame(maxWidth: 640)
            .navigationTitle("スライドパズル")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Image(systemName: "photo")
                    }
                    if image != nil {
                        Toggle(isOn: $showNumbers) { Image(systemName: "number") }
                    }
                    Button("シャッフル") { withAnimation(.snappy) { puzzle.shuffle() } }
                }
            }
            .onAppear { puzzle.shuffle() }
            .onChange(of: size) { _, n in withAnimation { puzzle.reset(n: n) } }
            .onChange(of: photoItem) { _, item in
                Task { @MainActor in
                    if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                        image = squareCrop(ui)
                        puzzle.shuffle()
                    }
                }
            }
        }
    }

    private var board: some View {
        GeometryReader { geo in
            let n = puzzle.n
            let side = geo.size.width / CGFloat(n)
            ZStack(alignment: .topLeading) {
                ForEach(1..<(n * n), id: \.self) { tile in
                    let pos = puzzle.tiles.firstIndex(of: tile) ?? 0
                    TileView(tile: tile, n: n, side: side, image: image, showNumber: image == nil || showNumbers,
                             correct: pos == tile - 1)
                        .offset(x: CGFloat(pos % n) * side, y: CGFloat(pos / n) * side)
                        .onTapGesture {
                            withAnimation(.snappy(duration: 0.18)) { puzzle.tap(position: pos) }
                        }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(4)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .sensoryFeedback(.selection, trigger: puzzle.moves)
    }

    private func squareCrop(_ image: UIImage) -> UIImage {
        let side = min(image.size.width, image.size.height)
        let rect = CGRect(x: (image.size.width - side) / 2, y: (image.size.height - side) / 2, width: side, height: side)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 900))
        return renderer.image { _ in
            image.draw(in: CGRect(x: -rect.minX * 900 / side, y: -rect.minY * 900 / side,
                                  width: image.size.width * 900 / side, height: image.size.height * 900 / side))
        }
    }
}

struct TileView: View {
    let tile: Int
    let n: Int
    let side: CGFloat
    let image: UIImage?
    let showNumber: Bool
    let correct: Bool

    var body: some View {
        let home = tile - 1
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: side * CGFloat(n), height: side * CGFloat(n))
                    .offset(x: -CGFloat(home % n) * side + (side * CGFloat(n) - side) / 2,
                            y: -CGFloat(home / n) * side + (side * CGFloat(n) - side) / 2)
                    .frame(width: side - 3, height: side - 3)
                    .clipped()
            } else {
                LinearGradient(colors: correct ? [.green, .mint] : [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            if showNumber {
                Text("\(tile)")
                    .font(.system(size: side * 0.4, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
            }
        }
        .frame(width: side - 3, height: side - 3)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.12))
    }
}
