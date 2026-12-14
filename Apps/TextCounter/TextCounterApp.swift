import SwiftUI
import NaturalLanguage

@main
struct TextCounterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct TextStats {
    let text: String

    var characters: Int { text.count }
    var withoutSpaces: Int { text.filter { !$0.isWhitespace }.count }
    var withoutNewlines: Int { text.filter { !$0.isNewline }.count }
    var lines: Int { text.isEmpty ? 0 : text.components(separatedBy: .newlines).count }
    var paragraphs: Int { text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count }
    var utf8Bytes: Int { text.utf8.count }
    var sjisBytes: Int { text.data(using: .shiftJIS, allowLossyConversion: true)?.count ?? 0 }
    var genkoPages: Double { Double(withoutNewlines) / 400 } // 400字詰め原稿用紙 (概算)
    var readingMinutes: Double { Double(withoutSpaces) / 500 } // 日本語 約500字/分

    var words: Int {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).count
    }

    var sentences: Int {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        return tokenizer.tokens(for: text.startIndex..<text.endIndex).count
    }

    var kanjiRatio: Double {
        let scalars = text.unicodeScalars.filter { !$0.properties.isWhitespace }
        guard !scalars.isEmpty else { return 0 }
        let kanji = scalars.filter { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }.count
        return Double(kanji) / Double(scalars.count)
    }

    var hiraganaCount: Int { text.unicodeScalars.filter { (0x3040...0x309F).contains($0.value) }.count }
    var katakanaCount: Int { text.unicodeScalars.filter { (0x30A0...0x30FF).contains($0.value) }.count }
    var asciiCount: Int { text.unicodeScalars.filter { $0.isASCII && !$0.properties.isWhitespace }.count }

    var language: String {
        guard let lang = NLLanguageRecognizer.dominantLanguage(for: text) else { return "-" }
        return Locale.current.localizedString(forLanguageCode: lang.rawValue) ?? lang.rawValue
    }
}

enum Transform: String, CaseIterable, Identifiable {
    case toHalf = "全角→半角"
    case toFull = "半角→全角"
    case toKatakana = "ひらがな→カタカナ"
    case toHiragana = "カタカナ→ひらがな"
    case toLatin = "ローマ字に"
    case upper = "大文字に"
    case lower = "小文字に"
    case trimLines = "行末の空白を削除"
    case removeBlankLines = "空行を削除"
    case removeNewlines = "改行を削除"
    var id: String { rawValue }

    func apply(_ s: String) -> String {
        switch self {
        case .toHalf: s.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? s
        case .toFull: s.applyingTransform(.fullwidthToHalfwidth, reverse: true) ?? s
        case .toKatakana: s.applyingTransform(.hiraganaToKatakana, reverse: false) ?? s
        case .toHiragana: s.applyingTransform(.hiraganaToKatakana, reverse: true) ?? s
        case .toLatin: s.applyingTransform(.toLatin, reverse: false) ?? s
        case .upper: s.uppercased()
        case .lower: s.lowercased()
        case .trimLines:
            s.components(separatedBy: "\n").map { line in
                var l = line
                while let last = l.last, last == " " || last == "\t" || last == "　" { l.removeLast() }
                return l
            }.joined(separator: "\n")
        case .removeBlankLines:
            s.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n")
        case .removeNewlines:
            s.replacingOccurrences(of: "\n", with: "")
        }
    }
}

struct ContentView: View {
    @AppStorage("draft") private var text = ""
    @AppStorage("limit") private var limit = 400
    @State private var history: [String] = []
    @State private var searchText = ""
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var stats: TextStats { TextStats(text: text) }

    var body: some View {
        NavigationStack {
            Group {
                if sizeClass == .regular {
                    HStack(spacing: 0) {
                        editor
                        Divider()
                        statsList.frame(width: 340)
                    }
                } else {
                    VStack(spacing: 0) {
                        editor.frame(maxHeight: .infinity)
                        Divider()
                        statsList.frame(maxHeight: 320)
                    }
                }
            }
            .navigationTitle("文字数カウント")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        if let last = history.popLast() { text = last }
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(history.isEmpty)
                    Menu {
                        ForEach(Transform.allCases) { t in
                            Button(t.rawValue) {
                                history.append(text)
                                text = t.apply(text)
                            }
                        }
                    } label: {
                        Label("変換", systemImage: "wand.and.stars")
                    }
                    Menu {
                        Button("全文コピー", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                        Button("貼り付け", systemImage: "doc.on.clipboard") {
                            if let s = UIPasteboard.general.string { history.append(text); text = s }
                        }
                        Button("クリア", systemImage: "trash", role: .destructive) {
                            history.append(text)
                            text = ""
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            TextEditor(text: $text)
                .font(.body)
                .padding(.horizontal, 8)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("ここに文章を入力・ペースト")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                }
            HStack {
                let over = stats.withoutNewlines > limit
                Text("\(stats.withoutNewlines) / \(limit)字")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(over ? Color.red : Color.primary)
                ProgressView(value: min(Double(stats.withoutNewlines), Double(limit)), total: Double(max(limit, 1)))
                    .tint(over ? .red : .accentColor)
                Menu("上限") {
                    ForEach([140, 200, 400, 800, 1000, 2000, 4000], id: \.self) { n in
                        Button("\(n)字") { limit = n }
                    }
                }
                .font(.caption)
            }
            .padding()
            .background(.bar)
        }
    }

    private var statsList: some View {
        let s = stats
        return List {
            Section("基本") {
                row("文字数", "\(s.characters)")
                row("空白・改行を除く", "\(s.withoutSpaces)")
                row("改行を除く", "\(s.withoutNewlines)")
                row("行数", "\(s.lines)")
                row("段落数", "\(s.paragraphs)")
                row("単語数", "\(s.words)")
                row("文の数", "\(s.sentences)")
            }
            Section("サイズ") {
                row("UTF-8", "\(s.utf8Bytes) バイト")
                row("Shift_JIS", "\(s.sjisBytes) バイト")
                row("原稿用紙 (400字)", String(format: "%.1f 枚", s.genkoPages))
                row("読了目安", String(format: "%.1f 分", s.readingMinutes))
            }
            Section("文字種") {
                row("漢字率", String(format: "%.1f%%", s.kanjiRatio * 100))
                row("ひらがな", "\(s.hiraganaCount)")
                row("カタカナ", "\(s.katakanaCount)")
                row("英数字・記号 (半角)", "\(s.asciiCount)")
                row("推定言語", s.language)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) {
            Text(value).monospacedDigit().bold()
        }
    }
}
