import SwiftUI
import SwiftData

enum TaskFilter: String, CaseIterable, Identifiable {
    case all = "すべて"
    case today = "今日"
    case overdue = "期限切れ"
    case important = "重要"
    var id: String { rawValue }
}

enum EditorTarget: Identifiable {
    case new
    case edit(TaskItem)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let task): "edit-\(task.persistentModelID.hashValue)"
        }
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \TaskItem.createdAt, order: .reverse) private var tasks: [TaskItem]
    @State private var searchText = ""
    @State private var filter: TaskFilter = .all
    @State private var editorTarget: EditorTarget?

    private func matches(_ task: TaskItem) -> Bool {
        if !searchText.isEmpty,
           !task.title.localizedCaseInsensitiveContains(searchText),
           !task.notes.localizedCaseInsensitiveContains(searchText) {
            return false
        }
        switch filter {
        case .all: return true
        case .today: return task.isDueToday
        case .overdue: return task.isOverdue
        case .important: return task.priority == .high
        }
    }

    private var filtered: [TaskItem] { tasks.filter(matches) }

    private var pending: [TaskItem] {
        filtered.filter { !$0.isDone }.sorted { a, b in
            if a.priorityRaw != b.priorityRaw { return a.priorityRaw > b.priorityRaw }
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?): return x < y
            case (.some, .none): return true
            case (.none, .some): return false
            default: return a.createdAt > b.createdAt
            }
        }
    }

    private var done: [TaskItem] {
        filtered.filter(\.isDone).sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    private var progress: Double {
        guard !tasks.isEmpty else { return 0 }
        return Double(tasks.filter(\.isDone).count) / Double(tasks.count)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("進捗")
                                .font(.headline)
                            Spacer()
                            Text("\(Int(progress * 100))%")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: progress)
                            .tint(.green)
                        Picker("フィルター", selection: $filter) {
                            ForEach(TaskFilter.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 4)
                }

                Section("未完了 (\(pending.count))") {
                    ForEach(pending) { task in
                        TaskRow(task: task)
                            .contentShape(Rectangle())
                            .onTapGesture { editorTarget = .edit(task) }
                    }
                    .onDelete { offsets in delete(offsets, from: pending) }
                }

                if !done.isEmpty {
                    Section("完了 (\(done.count))") {
                        ForEach(done) { task in
                            TaskRow(task: task)
                                .contentShape(Rectangle())
                                .onTapGesture { editorTarget = .edit(task) }
                        }
                        .onDelete { offsets in delete(offsets, from: done) }
                    }
                }
            }
            .overlay {
                if tasks.isEmpty {
                    ContentUnavailableView("タスクはありません",
                                           systemImage: "checklist",
                                           description: Text("右上の ＋ から追加しよう"))
                } else if filtered.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .searchable(text: $searchText, prompt: "タスクを検索")
            .navigationTitle("TodoFlow")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editorTarget = .new
                    } label: {
                        Label("追加", systemImage: "plus.circle.fill")
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("完了済みをすべて削除", systemImage: "trash", role: .destructive) {
                            withAnimation {
                                for t in tasks where t.isDone { context.delete(t) }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(item: $editorTarget) { target in
                TaskEditor(target: target)
            }
        }
    }

    private func delete(_ offsets: IndexSet, from list: [TaskItem]) {
        withAnimation {
            for index in offsets {
                context.delete(list[index])
            }
        }
    }
}

struct TaskRow: View {
    @Bindable var task: TaskItem

    var body: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) {
                    task.isDone.toggle()
                    task.completedAt = task.isDone ? .now : nil
                }
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(task.isDone ? Color.green : task.priority.color)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: task.isDone)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? Color.secondary : Color.primary)
                if !task.notes.isEmpty {
                    Text(task.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let due = task.dueDate {
                    Label(due.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                        .font(.caption2)
                        .foregroundStyle(task.isOverdue ? Color.red : Color.secondary)
                }
            }
            Spacer()
            if task.priority == .high && !task.isDone {
                Image(systemName: "flag.fill")
                    .foregroundStyle(.red)
            }
        }
        .padding(.vertical, 2)
    }
}

struct TaskEditor: View {
    let target: EditorTarget
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDue = false
    @State private var due = Date().addingTimeInterval(3600)
    @State private var priority: Priority = .medium

    private var isNew: Bool {
        if case .new = target { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("タイトル", text: $title)
                    TextField("メモ", text: $notes, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section("優先度") {
                    Picker("優先度", selection: $priority) {
                        ForEach(Priority.allCases) { p in
                            Text(p.label).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("期限") {
                    Toggle("期限を設定", isOn: $hasDue.animation())
                    if hasDue {
                        DatePicker("日時", selection: $due)
                    }
                }
                if case .edit(let task) = target {
                    Section {
                        Button("このタスクを削除", role: .destructive) {
                            context.delete(task)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? "新規タスク" : "タスクを編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard case .edit(let task) = target else { return }
        title = task.title
        notes = task.notes
        priority = task.priority
        if let d = task.dueDate {
            hasDue = true
            due = d
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        switch target {
        case .new:
            context.insert(TaskItem(title: trimmed, notes: notes, dueDate: hasDue ? due : nil, priority: priority))
        case .edit(let task):
            task.title = trimmed
            task.notes = notes
            task.priority = priority
            task.dueDate = hasDue ? due : nil
        }
        dismiss()
    }
}
