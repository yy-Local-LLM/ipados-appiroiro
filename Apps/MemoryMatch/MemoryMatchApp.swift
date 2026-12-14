import SwiftUI

@main
struct MemoryMatchApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct MemoryCard: Identifiable {
    let id = UUID()
    let symbol: String
    var isFaceUp = false
    var isMatched = false
}

enum Theme: String, CaseIterable, Identifiable {
    case animals = "どうぶつ", food = "たべもの", sports = "スポーツ", nature = "しぜん"
    var id: String { rawValue }
    var symbols: [String] {
        switch self {
        case .animals: ["🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐮", "🐷", "🐸", "🐵", "🐔", "🐧", "🦄"]
        case .food: ["🍎", "🍊", "🍋", "🍌", "🍉", "🍇", "🍓", "🍒", "🍑", "🍍", "🥝", "🍣", "🍙", "🍜", "🍕", "🍔", "🍩", "🍰"]
        case .sports: ["⚽️", "🏀", "🏈", "⚾️", "🎾", "🏐", "🏉", "🎱", "🏓", "🏸", "🥊", "⛳️", "🏹", "🎿", "🛹", "🥌", "🤿", "🏆"]
        case .nature: ["🌸", "🌻", "🌹", "🌷", "🍀", "🍁", "🍄", "🌵", "🌴", "🌙", "⭐️", "☀️", "🌈", "❄️", "🔥", "💧", "🌊", "⚡️"]
        }
    }
}

enum GridSize: Int, CaseIterable, Identifiable {
    case small = 12, medium = 20, large = 30, huge = 36
    var id: Int { rawValue }
    var columns: Int {
        switch self {
        case .small: 4
        case .medium: 5
        case .large: 6
        case .huge: 6
        }
    }
    var label: String { "\(rawValue)枚" }
}

@Observable
final class MemoryGame {
    var cards: [MemoryCard] = []
    var moves = 0
    var startDate: Date?
    var endDate: Date?
    var combo = 0
    var bestCombo = 0
    private var busy = false

    var isFinished: Bool { !cards.isEmpty && cards.allSatisfy(\.isMatched) }

    func start(theme: Theme, size: GridSize) {
        let symbols = theme.symbols.shuffled().prefix(size.rawValue / 2)
        cards = (symbols + symbols).shuffled().map { MemoryCard(symbol: $0) }
        moves = 0
        combo = 0
        bestCombo = 0
        startDate = nil
        endDate = nil
        busy = false
    }

    func flip(_ card: MemoryCard) {
        guard !busy, let index = cards.firstIndex(where: { $0.id == card.id }),
              !cards[index].isFaceUp, !cards[index].isMatched else { return }
        if startDate == nil { startDate = .now }
        cards[index].isFaceUp = true

        let faceUp = cards.indices.filter { cards[$0].isFaceUp && !cards[$0].isMatched }
        guard faceUp.count == 2 else { return }
        moves += 1
        let (a, b) = (faceUp[0], faceUp[1])
        if cards[a].symbol == cards[b].symbol {
            cards[a].isMatched = true
            cards[b].isMatched = true
            combo += 1
            bestCombo = max(bestCombo, combo)
            if isFinished { endDate = .now }
        } else {
            combo = 0
            busy = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(.easeInOut(duration: 0.3)) {
                    self.cards[a].isFaceUp = false
                    self.cards[b].isFaceUp = false
                }
                self.busy = false
            }
        }
    }
}

struct ContentView: View {
    @State private var game = MemoryGame()
    @State private var theme: Theme = .animals
    @State private var size: GridSize = .medium
    @AppStorage("best") private var bestData = Data()

    private var bests: [String: Int] { (try? JSONDecoder().decode([String: Int].self, from: bestData)) ?? [:] }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack {
                    stat("手数", "\(game.moves)")
                    stat("コンボ", "\(game.combo)")
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let t = game.startDate.map { Int((game.endDate ?? ctx.date).timeIntervalSince($0)) } ?? 0
                        stat("タイム", String(format: "%d:%02d", t / 60, t % 60))
                    }
                    stat("ベスト", bests[size.label].map { "\($0)手" } ?? "-")
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: size.columns), spacing: 10) {
                    ForEach(game.cards) { card in
                        CardView(card: card)
                            .aspectRatio(0.75, contentMode: .fit)
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.3)) { game.flip(card) }
                            }
                    }
                }
                .frame(maxWidth: 760)
                Spacer(minLength: 0)
            }
            .padding()
            .background(LinearGradient(colors: [.purple.opacity(0.2), .blue.opacity(0.15)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .navigationTitle("神経衰弱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("テーマ", selection: $theme) {
                            ForEach(Theme.allCases) { Text($0.rawValue).tag($0) }
                        }
                        Picker("枚数", selection: $size) {
                            ForEach(GridSize.allCases) { Text($0.label).tag($0) }
                        }
                    } label: {
                        Label("設定", systemImage: "slider.horizontal.3")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("リセット") { withAnimation { game.start(theme: theme, size: size) } }
                }
            }
            .onAppear { game.start(theme: theme, size: size) }
            .onChange(of: theme) { _, _ in withAnimation { game.start(theme: theme, size: size) } }
            .onChange(of: size) { _, _ in withAnimation { game.start(theme: theme, size: size) } }
            .onChange(of: game.isFinished) { _, finished in
                guard finished else { return }
                var b = bests
                if b[size.label].map({ game.moves < $0 }) ?? true {
                    b[size.label] = game.moves
                    bestData = (try? JSONEncoder().encode(b)) ?? Data()
                }
            }
            .overlay {
                if game.isFinished {
                    VStack(spacing: 12) {
                        Text("🎉 クリア！").font(.largeTitle.bold())
                        Text("\(game.moves)手 ・ 最大コンボ \(game.bestCombo)")
                        Button("もう一度") { withAnimation { game.start(theme: theme, size: size) } }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(32)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.headline.monospacedDigit())
        }
        .frame(maxWidth: .infinity)
    }
}

struct CardView: View {
    let card: MemoryCard

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                .overlay(
                    Text(card.symbol)
                        .font(.system(size: 200))
                        .minimumScaleFactor(0.01)
                        .padding(8)
                )
                .opacity(card.isFaceUp || card.isMatched ? 1 : 0)
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Image(systemName: "questionmark").font(.title.bold()).foregroundStyle(.white.opacity(0.5)))
                .opacity(card.isFaceUp || card.isMatched ? 0 : 1)
        }
        .rotation3DEffect(.degrees(card.isFaceUp || card.isMatched ? 0 : 180), axis: (x: 0, y: 1, z: 0))
        .scaleEffect(card.isMatched ? 0.92 : 1)
        .opacity(card.isMatched ? 0.55 : 1)
        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
    }
}
