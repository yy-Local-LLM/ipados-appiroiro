import SwiftUI
import SwiftData
import PhotosUI

@main
struct RecipeBoxApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Recipe.self)
    }
}

@Model
final class Recipe {
    var name: String
    var servings: Int
    var minutes: Int
    var ingredients: [String]
    var steps: [String]
    var category: String
    var isFavorite: Bool
    @Attribute(.externalStorage) var photo: Data?
    var memo: String
    var createdAt: Date

    init(name: String, servings: Int = 2, minutes: Int = 30, ingredients: [String] = [], steps: [String] = [], category: String = "主菜") {
        self.name = name
        self.servings = servings
        self.minutes = minutes
        self.ingredients = ingredients
        self.steps = steps
        self.category = category
        self.isFavorite = false
        self.memo = ""
        self.createdAt = .now
    }
}

let recipeCategories = ["主菜", "副菜", "汁物", "ご飯・麺", "お菓子", "パン", "飲み物", "その他"]

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Recipe.createdAt, order: .reverse) private var recipes: [Recipe]
    @State private var search = ""
    @State private var category: String?
    @State private var favoritesOnly = false
    @State private var editing: Recipe?
    @State private var selection: Recipe?

    private var filtered: [Recipe] {
        recipes.filter { r in
            (search.isEmpty || r.name.localizedCaseInsensitiveContains(search)
                || r.ingredients.contains { $0.localizedCaseInsensitiveContains(search) })
            && (category == nil || r.category == category)
            && (!favoritesOnly || r.isFavorite)
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            chip("すべて", selected: category == nil) { category = nil }
                            ForEach(recipeCategories, id: \.self) { c in
                                chip(c, selected: category == c) { category = c }
                            }
                        }
                    }
                    Toggle("お気に入りのみ", isOn: $favoritesOnly)
                }
                ForEach(filtered) { recipe in
                    NavigationLink(value: recipe) {
                        RecipeRow(recipe: recipe)
                    }
                    .swipeActions {
                        Button("削除", role: .destructive) { context.delete(recipe) }
                        Button("編集") { editing = recipe }.tint(.orange)
                    }
                }
            }
            .searchable(text: $search, prompt: "料理名・材料で検索")
            .navigationTitle("レシピ帳")
            .toolbar {
                Button {
                    let r = Recipe(name: "")
                    context.insert(r)
                    editing = r
                } label: {
                    Label("追加", systemImage: "plus")
                }
            }
            .overlay {
                if recipes.isEmpty {
                    ContentUnavailableView {
                        Label("レシピがありません", systemImage: "fork.knife")
                    } actions: {
                        Button("サンプルを追加") { addSample() }.buttonStyle(.borderedProminent)
                    }
                }
            }
        } detail: {
            if let selection {
                RecipeDetail(recipe: selection) { editing = selection }
            } else {
                ContentUnavailableView("レシピを選択", systemImage: "book")
            }
        }
        .sheet(item: $editing, onDismiss: cleanupEmpty) { RecipeEditor(recipe: $0) }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? Color.orange : Color(.tertiarySystemFill), in: Capsule())
                .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func cleanupEmpty() {
        for r in recipes where r.name.trimmingCharacters(in: .whitespaces).isEmpty {
            context.delete(r)
        }
    }

    private func addSample() {
        let r = Recipe(name: "肉じゃが", servings: 4, minutes: 40,
                       ingredients: ["牛こま肉 200g", "じゃがいも 4個", "玉ねぎ 1個", "にんじん 1本", "しらたき 1袋",
                                     "だし汁 400ml", "醤油 大さじ4", "砂糖 大さじ3", "みりん 大さじ3", "酒 大さじ2"],
                       steps: ["じゃがいもは一口大に切り、水にさらす。玉ねぎはくし切り、にんじんは乱切りにする。",
                               "鍋に油を熱し、牛肉を炒める。色が変わったら野菜を加えて炒める。",
                               "だし汁・酒・砂糖・みりんを加え、落とし蓋をして10分煮る。",
                               "醤油としらたきを加え、さらに15分ほど煮汁が少なくなるまで煮る。",
                               "火を止めて少し置き、味をしみこませたら完成。"],
                       category: "主菜")
        context.insert(r)
    }
}

struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let data = recipe.photo, let ui = UIImage(data: data) {
                    Image(uiImage: ui).resizable().scaledToFill()
                } else {
                    Image(systemName: "fork.knife").foregroundStyle(.orange)
                }
            }
            .frame(width: 56, height: 56)
            .background(Color.orange.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(recipe.name.isEmpty ? "(無題)" : recipe.name).font(.headline)
                    if recipe.isFavorite { Image(systemName: "heart.fill").foregroundStyle(.pink).font(.caption) }
                }
                Text("\(recipe.category) ・ \(recipe.minutes)分 ・ \(recipe.servings)人分")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct RecipeDetail: View {
    @Bindable var recipe: Recipe
    let onEdit: () -> Void
    @State private var scale = 1.0
    @State private var checked: Set<Int> = []
    @State private var cooking = false

    var body: some View {
        List {
            if let data = recipe.photo, let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 240)
                    .clipped()
                    .listRowInsets(EdgeInsets())
            }
            Section {
                HStack {
                    Label("\(recipe.minutes)分", systemImage: "clock")
                    Spacer()
                    Stepper("\(Int(Double(recipe.servings) * scale))人分", value: $scale, in: 0.5...4, step: 0.5)
                        .fixedSize()
                }
            }
            Section("材料") {
                ForEach(Array(recipe.ingredients.enumerated()), id: \.offset) { i, item in
                    Button {
                        if checked.contains(i) { checked.remove(i) } else { checked.insert(i) }
                    } label: {
                        HStack {
                            Image(systemName: checked.contains(i) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(checked.contains(i) ? Color.green : Color.secondary)
                            Text(scaled(item)).strikethrough(checked.contains(i))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Section("作り方") {
                ForEach(Array(recipe.steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.orange, in: Circle())
                        Text(step)
                    }
                    .padding(.vertical, 4)
                }
            }
            if !recipe.memo.isEmpty {
                Section("メモ") { Text(recipe.memo) }
            }
        }
        .navigationTitle(recipe.name)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    recipe.isFavorite.toggle()
                } label: {
                    Image(systemName: recipe.isFavorite ? "heart.fill" : "heart")
                }
                .tint(.pink)
                Button("調理モード", systemImage: "frying.pan") { cooking = true }
                    .disabled(recipe.steps.isEmpty)
                Button("編集", action: onEdit)
            }
        }
        .fullScreenCover(isPresented: $cooking) { CookingMode(recipe: recipe) }
        .onChange(of: recipe.persistentModelID) { _, _ in
            scale = 1
            checked = []
        }
    }

    /// 文字列中の数値を人数比でスケーリング ("200g" → "400g")
    private func scaled(_ text: String) -> String {
        guard scale != 1 else { return text }
        var result = ""
        var number = ""
        func flush() {
            if let v = Double(number) {
                let s = v * scale
                result += s == s.rounded() ? String(Int(s)) : String(format: "%.1f", s)
            } else {
                result += number
            }
            number = ""
        }
        for ch in text {
            if ch.isASCII && (ch.isNumber || (ch == "." && !number.isEmpty)) {
                number.append(ch)
            } else {
                flush()
                result.append(ch)
            }
        }
        flush()
        return result
    }
}

struct CookingMode: View {
    let recipe: Recipe
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button("終了") { dismiss() }
                Spacer()
                Text("ステップ \(index + 1) / \(recipe.steps.count)").font(.headline)
            }
            ProgressView(value: Double(index + 1), total: Double(recipe.steps.count))
                .tint(.orange)
            Spacer()
            Text(recipe.steps[index])
                .font(.system(size: 34, weight: .semibold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.4)
                .id(index)
                .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
            Spacer()
            HStack(spacing: 20) {
                Button {
                    withAnimation { index -= 1 }
                } label: {
                    Label("前へ", systemImage: "chevron.left").frame(maxWidth: .infinity).padding()
                }
                .buttonStyle(.bordered)
                .disabled(index == 0)
                Button {
                    if index == recipe.steps.count - 1 { dismiss() } else { withAnimation { index += 1 } }
                } label: {
                    Label(index == recipe.steps.count - 1 ? "完成！" : "次へ", systemImage: "chevron.right")
                        .frame(maxWidth: .infinity).padding()
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
            }
            .font(.title3.bold())
        }
        .padding(32)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

struct RecipeEditor: View {
    @Bindable var recipe: Recipe
    @Environment(\.dismiss) private var dismiss
    @State private var photoItem: PhotosPickerItem?
    @State private var ingredientsText = ""
    @State private var stepsText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("料理名", text: $recipe.name)
                    Picker("カテゴリ", selection: $recipe.category) {
                        ForEach(recipeCategories, id: \.self) { Text($0).tag($0) }
                    }
                    Stepper("\(recipe.servings)人分", value: $recipe.servings, in: 1...20)
                    Stepper("調理時間 \(recipe.minutes)分", value: $recipe.minutes, in: 5...300, step: 5)
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(recipe.photo == nil ? "写真を追加" : "写真を変更", systemImage: "photo")
                    }
                }
                Section {
                    TextEditor(text: $ingredientsText).frame(minHeight: 120)
                } header: {
                    Text("材料 (1行に1つ)")
                }
                Section {
                    TextEditor(text: $stepsText).frame(minHeight: 160)
                } header: {
                    Text("作り方 (1行に1ステップ)")
                }
                Section("メモ") {
                    TextField("コツ・アレンジなど", text: $recipe.memo, axis: .vertical)
                }
            }
            .navigationTitle("レシピを編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") {
                        recipe.ingredients = lines(ingredientsText)
                        recipe.steps = lines(stepsText)
                        dismiss()
                    }
                }
            }
            .onAppear {
                ingredientsText = recipe.ingredients.joined(separator: "\n")
                stepsText = recipe.steps.joined(separator: "\n")
            }
            .onChange(of: photoItem) { _, item in
                Task { @MainActor in
                    if let data = try? await item?.loadTransferable(type: Data.self),
                       let ui = UIImage(data: data) {
                        recipe.photo = ui.jpegData(compressionQuality: 0.7)
                    }
                }
            }
        }
    }

    private func lines(_ text: String) -> [String] {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}
