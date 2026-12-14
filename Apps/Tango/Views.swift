import SwiftUI
import SwiftData

struct DeckListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.createdAt) private var decks: [Deck]
    @State private var newDeckName = ""
    @State private var showingNewDeck = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(decks) { deck in
                    NavigationLink(value: deck) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(deck.name).font(.headline)
                                Text("\(deck.cards.count)枚 ・ 習得 \(deck.masteredCount)枚")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !deck.dueCards.isEmpty {
                                Text("\(deck.dueCards.count)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.red, in: Capsule())
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(decks[i]) }
                }
            }
            .navigationTitle("単語帳")
            .navigationDestination(for: Deck.self) { DeckDetailView(deck: $0) }
            .toolbar {
                Button {
                    showingNewDeck = true
                } label: {
                    Label("新しい単語帳", systemImage: "plus")
                }
            }
            .alert("新しい単語帳", isPresented: $showingNewDeck) {
                TextField("名前", text: $newDeckName)
                Button("作成") {
                    guard !newDeckName.isEmpty else { return }
                    context.insert(Deck(name: newDeckName))
                    newDeckName = ""
                }
                Button("キャンセル", role: .cancel) { newDeckName = "" }
            }
            .overlay {
                if decks.isEmpty {
                    ContentUnavailableView {
                        Label("単語帳がありません", systemImage: "rectangle.stack")
                    } description: {
                        Text("サンプルで試してみる？")
                    } actions: {
                        Button("サンプルを追加") { addSample() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        }
    }

    private func addSample() {
        let deck = Deck(name: "英単語 基礎")
        context.insert(deck)
        let pairs = [("apple", "りんご"), ("library", "図書館"), ("borrow", "借りる"), ("weather", "天気"),
                     ("journey", "旅"), ("improve", "改善する"), ("decide", "決める"), ("curious", "好奇心が強い"),
                     ("ancient", "古代の"), ("opportunity", "機会")]
        for (f, b) in pairs {
            let card = Card(front: f, back: b)
            card.deck = deck
            context.insert(card)
        }
    }
}

struct DeckDetailView: View {
    @Bindable var deck: Deck
    @Environment(\.modelContext) private var context
    @State private var front = ""
    @State private var back = ""
    @State private var showingImport = false
    @State private var studying = false

    var body: some View {
        List {
            Section {
                Button {
                    studying = true
                } label: {
                    HStack {
                        Image(systemName: "play.circle.fill").font(.largeTitle)
                        VStack(alignment: .leading) {
                            Text("学習をはじめる").font(.headline)
                            Text("復習待ち \(deck.dueCards.count)枚").font(.caption)
                        }
                    }
                }
                .disabled(deck.cards.isEmpty)
                ProgressView(value: Double(deck.masteredCount), total: Double(max(deck.cards.count, 1))) {
                    Text("習得率")
                }
            }

            Section("カードを追加") {
                TextField("表 (問題)", text: $front)
                TextField("裏 (答え)", text: $back)
                Button("追加") {
                    let card = Card(front: front, back: back)
                    card.deck = deck
                    context.insert(card)
                    front = ""
                    back = ""
                }
                .disabled(front.isEmpty || back.isEmpty)
            }

            Section("カード一覧 (\(deck.cards.count))") {
                ForEach(deck.cards.sorted { $0.front < $1.front }) { card in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(card.front).font(.headline)
                            Text(card.back).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        HStack(spacing: 2) {
                            ForEach(0..<5, id: \.self) { i in
                                Circle()
                                    .fill(i < card.box ? Color.green : Color.gray.opacity(0.25))
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                    .swipeActions {
                        Button("削除", role: .destructive) { context.delete(card) }
                    }
                }
            }
        }
        .navigationTitle(deck.name)
        .toolbar {
            Button {
                showingImport = true
            } label: {
                Label("一括インポート", systemImage: "square.and.arrow.down")
            }
        }
        .sheet(isPresented: $showingImport) { ImportView(deck: deck) }
        .fullScreenCover(isPresented: $studying) { StudyView(deck: deck) }
    }
}

struct ImportView: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var text = ""

    private var parsed: [(String, String)] {
        text.split(separator: "\n").compactMap { line in
            let separators: [Character] = ["\t", ",", "："]
            for sep in separators {
                let parts = line.split(separator: sep, maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty { return (parts[0], parts[1]) }
            }
            return nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 200)
                        .font(.system(.body, design: .monospaced))
                } header: {
                    Text("1行に1枚")
                } footer: {
                    Text("「表,裏」「表<タブ>裏」「表：裏」の形式に対応。スプレッドシートからのコピペもOK。")
                }
                Section("プレビュー (\(parsed.count)枚)") {
                    ForEach(Array(parsed.prefix(20).enumerated()), id: \.offset) { _, pair in
                        LabeledContent(pair.0, value: pair.1)
                    }
                }
            }
            .navigationTitle("一括インポート")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") {
                        for (f, b) in parsed {
                            let card = Card(front: f, back: b)
                            card.deck = deck
                            context.insert(card)
                        }
                        dismiss()
                    }
                    .disabled(parsed.isEmpty)
                }
            }
        }
    }
}

struct StudyView: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @State private var queue: [Card] = []
    @State private var flipped = false
    @State private var correct = 0
    @State private var wrong = 0
    @State private var reversed = false
    @State private var offset: CGSize = .zero

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if let card = queue.first {
                    Text("残り \(queue.count)枚")
                        .foregroundStyle(.secondary)
                    cardView(card)
                        .offset(offset)
                        .rotationEffect(.degrees(Double(offset.width / 20)))
                        .gesture(
                            DragGesture()
                                .onChanged { offset = $0.translation }
                                .onEnded { value in
                                    if value.translation.width > 120 { answer(true) }
                                    else if value.translation.width < -120 { answer(false) }
                                    else { withAnimation(.spring) { offset = .zero } }
                                }
                        )
                    if flipped {
                        HStack(spacing: 20) {
                            answerButton("まだ", systemImage: "xmark", color: .red) { answer(false) }
                            answerButton("覚えた", systemImage: "checkmark", color: .green) { answer(true) }
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        Text("タップでめくる ・ 左右スワイプで回答")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    finished
                }
            }
            .padding()
            .frame(maxWidth: 700)
            .animation(.snappy, value: flipped)
            .navigationTitle(deck.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("終了") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Toggle(isOn: $reversed) { Image(systemName: "arrow.left.arrow.right") }
                }
            }
            .onAppear {
                let due = deck.dueCards
                queue = (due.isEmpty ? deck.cards : due).shuffled()
            }
        }
    }

    private func cardView(_ card: Card) -> some View {
        let question = reversed ? card.back : card.front
        let answerText = reversed ? card.front : card.back
        return ZStack {
            face(question, label: "問題", color: .blue)
                .opacity(flipped ? 0 : 1)
            face(answerText, label: "答え", color: .green)
                .opacity(flipped ? 1 : 0)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture {
            withAnimation(.spring(duration: 0.5)) { flipped.toggle() }
        }
    }

    private func face(_ text: String, label: String, color: Color) -> some View {
        VStack {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(color)
            Spacer()
            Text(text)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.3)
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .background(.background, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(color.opacity(0.4), lineWidth: 2))
        .shadow(color: .black.opacity(0.1), radius: 12, y: 6)
    }

    private func answerButton(_ title: String, systemImage: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.title3.bold())
                .frame(maxWidth: .infinity)
                .padding()
        }
        .buttonStyle(.borderedProminent)
        .tint(color)
    }

    private var finished: some View {
        VStack(spacing: 16) {
            Text("🎉").font(.system(size: 80))
            Text("おつかれさま！").font(.largeTitle.bold())
            Text("正解 \(correct) ・ 不正解 \(wrong)").font(.title3)
            Button("閉じる") { dismiss() }
                .buttonStyle(.borderedProminent)
        }
    }

    private func answer(_ isCorrect: Bool) {
        guard let card = queue.first else { return }
        card.answer(correct: isCorrect)
        if isCorrect { correct += 1 } else { wrong += 1 }
        withAnimation(.spring) {
            offset = .zero
            flipped = false
            queue.removeFirst()
            if !isCorrect { queue.append(card) } // 間違えたカードはもう一度
        }
    }
}
