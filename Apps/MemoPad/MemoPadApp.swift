import SwiftUI
import SwiftData

@main
struct MemoPadApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Note.self)
    }
}

@Model
final class Note {
    var text: String
    var isPinned: Bool
    var createdAt: Date
    var updatedAt: Date

    init(text: String = "") {
        self.text = text
        self.isPinned = false
        self.createdAt = .now
        self.updatedAt = .now
    }

    var title: String {
        let first = text.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? ""
        let cleaned = first.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespaces))
        return cleaned.isEmpty ? "新規メモ" : cleaned
    }

    var preview: String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.dropFirst().first.map(String.init) ?? "追加テキストなし"
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Note.updatedAt, order: .reverse) private var notes: [Note]
    @State private var selection: Note?
    @State private var searchText = ""

    private var filtered: [Note] {
        let base = searchText.isEmpty ? notes : notes.filter { $0.text.localizedCaseInsensitiveContains(searchText) }
        return base.filter(\.isPinned) + base.filter { !$0.isPinned }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(filtered) { note in
                    NavigationLink(value: note) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                if note.isPinned {
                                    Image(systemName: "pin.fill").foregroundStyle(.orange).font(.caption)
                                }
                                Text(note.title).font(.headline).lineLimit(1)
                            }
                            HStack {
                                Text(note.updatedAt.formatted(.relative(presentation: .named)))
                                Text(note.preview).lineLimit(1)
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            note.isPinned.toggle()
                        } label: {
                            Label(note.isPinned ? "ピン解除" : "ピン留め", systemImage: note.isPinned ? "pin.slash" : "pin")
                        }
                        .tint(.orange)
                    }
                }
                .onDelete { offsets in
                    for i in offsets {
                        let note = filtered[i]
                        if selection == note { selection = nil }
                        context.delete(note)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "メモを検索")
            .navigationTitle("メモ")
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    HStack {
                        Text("\(notes.count)件のメモ").font(.caption)
                        Spacer()
                        Button {
                            let note = Note()
                            context.insert(note)
                            selection = note
                        } label: {
                            Image(systemName: "square.and.pencil")
                        }
                    }
                }
            }
            .overlay {
                if notes.isEmpty {
                    ContentUnavailableView("メモがありません", systemImage: "note.text",
                                           description: Text("右下のボタンで新規作成"))
                }
            }
        } detail: {
            if let selection {
                NoteEditor(note: selection)
                    .id(selection.persistentModelID)
            } else {
                ContentUnavailableView("メモを選択", systemImage: "note.text")
            }
        }
    }
}

struct NoteEditor: View {
    @Bindable var note: Note
    @State private var showPreview = false
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if showPreview {
                ScrollView {
                    MarkdownView(text: note.text)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                TextEditor(text: $note.text)
                    .font(.body)
                    .padding(.horizontal)
                    .focused($focused)
                    .onChange(of: note.text) { _, _ in note.updatedAt = .now }
            }
        }
        .navigationTitle(note.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Picker("表示", selection: $showPreview) {
                    Image(systemName: "pencil").tag(false)
                    Image(systemName: "eye").tag(true)
                }
                .pickerStyle(.segmented)
                ShareLink(item: note.text)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Button("# ") { note.text += "\n# " }
                Button("・") { note.text += "\n- " }
                Button("☐") { note.text += "\n- [ ] " }
                Spacer()
                Text("\(note.text.count)文字").font(.caption).foregroundStyle(.secondary)
                Button("完了") { focused = false }
            }
        }
        .onAppear {
            if note.text.isEmpty { focused = true }
        }
    }
}

/// 見出し・箇条書き・チェックボックス・引用・コードに対応したシンプルなMarkdown表示
struct MarkdownView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                lineView(line)
            }
        }
    }

    @ViewBuilder
    private func lineView(_ line: String) -> some View {
        if line.hasPrefix("### ") {
            Text(inline(String(line.dropFirst(4)))).font(.title3.bold())
        } else if line.hasPrefix("## ") {
            Text(inline(String(line.dropFirst(3)))).font(.title2.bold())
        } else if line.hasPrefix("# ") {
            Text(inline(String(line.dropFirst(2)))).font(.largeTitle.bold())
        } else if line.hasPrefix("- [ ] ") {
            Label { Text(inline(String(line.dropFirst(6)))) } icon: { Image(systemName: "square") }
        } else if line.hasPrefix("- [x] ") {
            Label { Text(inline(String(line.dropFirst(6)))).strikethrough() } icon: {
                Image(systemName: "checkmark.square.fill").foregroundStyle(.green)
            }
        } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
            HStack(alignment: .firstTextBaseline) {
                Text("•")
                Text(inline(String(line.dropFirst(2))))
            }
        } else if line.hasPrefix("> ") {
            Text(inline(String(line.dropFirst(2))))
                .italic()
                .foregroundStyle(.secondary)
                .padding(.leading, 10)
                .overlay(alignment: .leading) { Rectangle().fill(.tint).frame(width: 3) }
        } else if line.hasPrefix("    ") || line.hasPrefix("\t") {
            Text(line)
                .font(.system(.body, design: .monospaced))
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 6))
        } else if line == "---" {
            Divider()
        } else if line.isEmpty {
            Spacer().frame(height: 4)
        } else {
            Text(inline(line))
        }
    }

    private func inline(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(s)
    }
}
