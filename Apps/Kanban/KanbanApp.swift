import SwiftUI
import SwiftData

@main
struct KanbanApp: App {
    var body: some Scene {
        WindowGroup {
            BoardView()
        }
        .modelContainer(for: KanbanCard.self)
    }
}

enum Column: String, CaseIterable, Identifiable {
    case backlog = "アイデア"
    case todo = "ToDo"
    case doing = "作業中"
    case done = "完了"
    var id: String { rawValue }

    var color: Color {
        switch self {
        case .backlog: .gray
        case .todo: .blue
        case .doing: .orange
        case .done: .green
        }
    }

    var icon: String {
        switch self {
        case .backlog: "lightbulb"
        case .todo: "tray"
        case .doing: "hammer"
        case .done: "checkmark.seal"
        }
    }
}

let labelColors: [Color] = [.clear, .red, .orange, .yellow, .green, .blue, .purple]

@Model
final class KanbanCard {
    var uid: UUID
    var title: String
    var detail: String
    var column: String
    var order: Double
    var labelIndex: Int
    var dueDate: Date?
    var createdAt: Date

    init(title: String, column: Column, order: Double) {
        self.uid = UUID()
        self.title = title
        self.detail = ""
        self.column = column.rawValue
        self.order = order
        self.labelIndex = 0
        self.createdAt = .now
    }
}

struct BoardView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \KanbanCard.order) private var cards: [KanbanCard]
    @State private var editing: KanbanCard?
    @State private var targeted: Column?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationStack {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Column.allCases) { column in
                        columnView(column)
                            .frame(width: sizeClass == .regular ? 300 : 280)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("かんばん")
            .sheet(item: $editing) { CardEditor(card: $0) }
        }
    }

    private func columnView(_ column: Column) -> some View {
        let items = cards.filter { $0.column == column.rawValue }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(column.rawValue, systemImage: column.icon)
                    .font(.headline)
                    .foregroundStyle(column.color)
                Text("\(items.count)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(column.color.opacity(0.15), in: Capsule())
                Spacer()
                Button {
                    let card = KanbanCard(title: "新しいカード", column: column, order: (items.last?.order ?? 0) + 1)
                    context.insert(card)
                    editing = card
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(items) { card in
                        CardView(card: card)
                            .onTapGesture { editing = card }
                            .draggable(card.uid.uuidString) {
                                CardView(card: card).frame(width: 260).opacity(0.9)
                            }
                            .dropDestination(for: String.self) { ids, _ in
                                move(ids, to: column, before: card)
                            }
                            .contextMenu {
                                ForEach(Column.allCases.filter { $0 != column }) { c in
                                    Button("「\(c.rawValue)」へ移動") {
                                        withAnimation {
                                            card.column = c.rawValue
                                            card.order = (cards.filter { $0.column == c.rawValue }.last?.order ?? 0) + 1
                                        }
                                    }
                                }
                                Button("削除", systemImage: "trash", role: .destructive) { context.delete(card) }
                            }
                    }
                    if items.isEmpty {
                        Text("ここにドロップ")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 80)
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5])).foregroundStyle(.secondary))
                    }
                }
                .padding(2)
            }
        }
        .padding()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(targeted == column ? column.color.opacity(0.12) : Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20))
        .dropDestination(for: String.self) { ids, _ in
            move(ids, to: column, before: nil)
        } isTargeted: { inside in
            withAnimation { targeted = inside ? column : (targeted == column ? nil : targeted) }
        }
    }

    private func move(_ ids: [String], to column: Column, before target: KanbanCard?) -> Bool {
        let columnCards = cards.filter { $0.column == column.rawValue }
        for id in ids {
            guard let card = cards.first(where: { $0.uid.uuidString == id }), card !== target else { continue }
            withAnimation(.snappy) {
                card.column = column.rawValue
                if let target, let index = columnCards.firstIndex(where: { $0 === target }) {
                    let prev = index > 0 ? columnCards[index - 1].order : target.order - 1
                    card.order = (prev + target.order) / 2
                } else {
                    card.order = (columnCards.last?.order ?? 0) + 1
                }
            }
        }
        return true
    }
}

struct CardView: View {
    let card: KanbanCard

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if card.labelIndex > 0 {
                Capsule()
                    .fill(labelColors[card.labelIndex])
                    .frame(width: 40, height: 6)
            }
            Text(card.title).font(.subheadline.bold())
            if !card.detail.isEmpty {
                Text(card.detail).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
            if let due = card.dueDate {
                Label(due.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                    .font(.caption2)
                    .foregroundStyle(due < .now && card.column != Column.done.rawValue ? Color.red : Color.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
    }
}

struct CardEditor: View {
    @Bindable var card: KanbanCard
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var hasDue = false
    @State private var due = Date()

    var body: some View {
        NavigationStack {
            Form {
                TextField("タイトル", text: $card.title)
                TextField("詳細", text: $card.detail, axis: .vertical).lineLimit(3...10)
                Picker("列", selection: $card.column) {
                    ForEach(Column.allCases) { Text($0.rawValue).tag($0.rawValue) }
                }
                Picker("ラベル", selection: $card.labelIndex) {
                    Text("なし").tag(0)
                    ForEach(1..<labelColors.count, id: \.self) { i in
                        Image(systemName: "circle.fill").foregroundStyle(labelColors[i]).tag(i)
                    }
                }
                .pickerStyle(.palette)
                Toggle("期限", isOn: $hasDue)
                if hasDue {
                    DatePicker("期限日", selection: $due, displayedComponents: .date)
                }
                Section {
                    Button("カードを削除", role: .destructive) {
                        context.delete(card)
                        dismiss()
                    }
                }
            }
            .navigationTitle("カードを編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("完了") {
                    card.dueDate = hasDue ? due : nil
                    dismiss()
                }
            }
            .onAppear {
                hasDue = card.dueDate != nil
                due = card.dueDate ?? .now
            }
        }
    }
}
