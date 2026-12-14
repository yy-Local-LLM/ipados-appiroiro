import SwiftUI
import SwiftData

@main
struct ShoppingListApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: ShopItem.self)
    }
}

@Model
final class ShopItem {
    var name: String
    var quantity: Int
    var section: String
    var isChecked: Bool
    var createdAt: Date
    var purchaseCount: Int

    init(name: String, section: String) {
        self.name = name
        self.quantity = 1
        self.section = section
        self.isChecked = false
        self.createdAt = .now
        self.purchaseCount = 0
    }
}

struct StoreSection {
    let name: String
    let icon: String
    let keywords: [String]

    static let all: [StoreSection] = [
        .init(name: "野菜・果物", icon: "carrot.fill", keywords: ["キャベツ", "にんじん", "玉ねぎ", "トマト", "レタス", "きゅうり", "じゃがいも", "ねぎ", "もやし", "りんご", "バナナ", "みかん", "大根", "白菜", "ほうれん草", "ピーマン", "なす", "きのこ", "しめじ", "いちご"]),
        .init(name: "肉・魚", icon: "fish.fill", keywords: ["豚", "牛", "鶏", "ひき肉", "ハム", "ベーコン", "ソーセージ", "鮭", "まぐろ", "さば", "えび", "いか", "刺身", "ツナ"]),
        .init(name: "乳製品・卵", icon: "oval.portrait.fill", keywords: ["牛乳", "卵", "たまご", "ヨーグルト", "チーズ", "バター", "生クリーム"]),
        .init(name: "パン・米・麺", icon: "takeoutbag.and.cup.and.straw.fill", keywords: ["パン", "食パン", "米", "うどん", "そば", "パスタ", "ラーメン", "そうめん"]),
        .init(name: "調味料", icon: "drop.fill", keywords: ["醤油", "しょうゆ", "味噌", "みそ", "塩", "砂糖", "酢", "油", "マヨネーズ", "ケチャップ", "みりん", "ソース", "だし", "コンソメ"]),
        .init(name: "飲み物", icon: "cup.and.saucer.fill", keywords: ["水", "お茶", "コーヒー", "ジュース", "ビール", "炭酸", "紅茶"]),
        .init(name: "お菓子", icon: "birthday.cake.fill", keywords: ["チョコ", "ポテチ", "クッキー", "アイス", "グミ", "せんべい"]),
        .init(name: "日用品", icon: "basket.fill", keywords: ["ティッシュ", "トイレットペーパー", "洗剤", "シャンプー", "歯ブラシ", "歯磨き", "ゴミ袋", "ラップ", "電池", "マスク"]),
        .init(name: "その他", icon: "ellipsis.circle.fill", keywords: []),
    ]

    static func guess(_ name: String) -> String {
        all.first { section in section.keywords.contains { name.contains($0) } }?.name ?? "その他"
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ShopItem.createdAt) private var items: [ShopItem]
    @State private var newName = ""
    @FocusState private var inputFocused: Bool

    private var active: [ShopItem] { items.filter { !$0.isChecked && $0.quantity > 0 } }
    private var checked: [ShopItem] { items.filter(\.isChecked) }

    /// 過去に買ったもの (リストにないもの) をよく買う順に
    private var suggestions: [ShopItem] {
        items.filter { $0.quantity == 0 }
            .sorted { $0.purchaseCount > $1.purchaseCount }
            .prefix(12)
            .map { $0 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("買うものを入力", text: $newName)
                            .focused($inputFocused)
                            .onSubmit(add)
                            .submitLabel(.done)
                        Button(action: add) {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(suggestions) { item in
                                    Button {
                                        withAnimation {
                                            item.quantity = 1
                                            item.isChecked = false
                                            item.createdAt = .now
                                        }
                                    } label: {
                                        Text("+ \(item.name)")
                                            .font(.caption)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color.accentColor.opacity(0.12), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                ForEach(StoreSection.all, id: \.name) { section in
                    let sectionItems = active.filter { $0.section == section.name }
                    if !sectionItems.isEmpty {
                        Section {
                            ForEach(sectionItems) { item in
                                ItemRow(item: item)
                            }
                            .onDelete { offsets in
                                for i in offsets { sectionItems[i].quantity = 0 }
                            }
                        } header: {
                            Label(section.name, systemImage: section.icon)
                        }
                    }
                }

                if !checked.isEmpty {
                    Section {
                        ForEach(checked) { item in
                            ItemRow(item: item)
                        }
                    } header: {
                        HStack {
                            Text("カゴに入れた (\(checked.count))")
                            Spacer()
                            Button("買い物完了") { finishShopping() }
                                .font(.caption.bold())
                        }
                    }
                }
            }
            .overlay {
                if active.isEmpty && checked.isEmpty {
                    ContentUnavailableView("リストは空っぽ", systemImage: "cart",
                                           description: Text("上の欄から追加してね。売り場ごとに自動で分類するよ"))
                        .allowsHitTesting(false)
                }
            }
            .navigationTitle("買い物リスト")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: active.map { "・\($0.name)\($0.quantity > 1 ? " ×\($0.quantity)" : "")" }.joined(separator: "\n"))
                        .disabled(active.isEmpty)
                }
            }
        }
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        if let existing = items.first(where: { $0.name == name }) {
            existing.quantity = max(1, existing.quantity + (existing.isChecked ? 0 : 1))
            existing.isChecked = false
        } else {
            context.insert(ShopItem(name: name, section: StoreSection.guess(name)))
        }
        newName = ""
        inputFocused = true
    }

    private func finishShopping() {
        withAnimation {
            for item in checked {
                item.purchaseCount += 1
                item.quantity = 0
                item.isChecked = false
            }
        }
    }
}

struct ItemRow: View {
    @Bindable var item: ShopItem

    var body: some View {
        HStack {
            Button {
                withAnimation(.snappy) { item.isChecked.toggle() }
            } label: {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isChecked ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: item.isChecked)
            Text(item.name)
                .strikethrough(item.isChecked)
                .foregroundStyle(item.isChecked ? Color.secondary : Color.primary)
            Spacer()
            if !item.isChecked {
                Stepper("×\(item.quantity)", value: $item.quantity, in: 1...99)
                    .fixedSize()
                    .font(.caption)
            }
        }
        .contextMenu {
            Picker("売り場", selection: $item.section) {
                ForEach(StoreSection.all, id: \.name) { Label($0.name, systemImage: $0.icon).tag($0.name) }
            }
        }
    }
}
