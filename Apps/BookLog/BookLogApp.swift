import SwiftUI
import SwiftData
import Charts

@main
struct BookLogApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                ShelfView()
                    .tabItem { Label("本棚", systemImage: "books.vertical") }
                StatsView()
                    .tabItem { Label("記録", systemImage: "chart.bar") }
            }
        }
        .modelContainer(for: Book.self)
    }
}

enum ReadingStatus: String, CaseIterable, Identifiable {
    case wantToRead = "読みたい"
    case reading = "読書中"
    case finished = "読了"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .wantToRead: .gray
        case .reading: .blue
        case .finished: .green
        }
    }
}

@Model
final class Book {
    var title: String
    var author: String
    var totalPages: Int
    var currentPage: Int
    var status: String
    var rating: Int
    var review: String
    var coverHue: Double
    var addedAt: Date
    var startedAt: Date?
    var finishedAt: Date?

    init(title: String, author: String, totalPages: Int) {
        self.title = title
        self.author = author
        self.totalPages = totalPages
        self.currentPage = 0
        self.status = ReadingStatus.wantToRead.rawValue
        self.rating = 0
        self.review = ""
        self.coverHue = Double.random(in: 0...1)
        self.addedAt = .now
    }

    var readingStatus: ReadingStatus { ReadingStatus(rawValue: status) ?? .wantToRead }
    var progress: Double { totalPages > 0 ? Double(currentPage) / Double(totalPages) : 0 }
}

struct BookCover: View {
    let book: Book
    var width: CGFloat = 60

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hue: book.coverHue, saturation: 0.6, brightness: 0.85),
                                    Color(hue: book.coverHue, saturation: 0.8, brightness: 0.55)],
                           startPoint: .top, endPoint: .bottom)
            Text(book.title)
                .font(.system(size: width * 0.16, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(4)
                .minimumScaleFactor(0.5)
        }
        .frame(width: width, height: width * 1.45)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .shadow(radius: 2, x: 2, y: 2)
    }
}

struct ShelfView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Book.addedAt, order: .reverse) private var books: [Book]
    @State private var filter: ReadingStatus = .reading
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                Picker("状態", selection: $filter) {
                    ForEach(ReadingStatus.allCases) { s in
                        Text("\(s.rawValue) (\(books.filter { $0.readingStatus == s }.count))").tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                ForEach(books.filter { $0.readingStatus == filter }) { book in
                    NavigationLink(value: book) {
                        HStack(spacing: 14) {
                            BookCover(book: book)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(book.title).font(.headline)
                                Text(book.author).font(.caption).foregroundStyle(.secondary)
                                if book.readingStatus == .reading {
                                    ProgressView(value: book.progress)
                                    Text("\(book.currentPage) / \(book.totalPages)ページ").font(.caption2).foregroundStyle(.secondary)
                                } else if book.readingStatus == .finished {
                                    StarRating(rating: book.rating)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .onDelete { offsets in
                    let list = books.filter { $0.readingStatus == filter }
                    for i in offsets { context.delete(list[i]) }
                }
            }
            .navigationTitle("読書記録")
            .navigationDestination(for: Book.self) { BookDetail(book: $0) }
            .toolbar {
                Button { showingAdd = true } label: { Label("本を追加", systemImage: "plus") }
            }
            .sheet(isPresented: $showingAdd) { AddBookView() }
        }
    }
}

struct StarRating: View {
    let rating: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: i <= rating ? "star.fill" : "star")
                    .foregroundStyle(.yellow)
                    .font(.caption)
            }
        }
    }
}

struct BookDetail: View {
    @Bindable var book: Book
    @State private var pageInput = 0

    var body: some View {
        Form {
            Section {
                HStack(spacing: 20) {
                    BookCover(book: book, width: 100)
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("タイトル", text: $book.title).font(.title3.bold())
                        TextField("著者", text: $book.author).foregroundStyle(.secondary)
                        Stepper("\(book.totalPages)ページ", value: $book.totalPages, in: 1...5000)
                    }
                }
            }
            Section("状態") {
                Picker("状態", selection: Binding(get: { book.readingStatus }, set: { setStatus($0) })) {
                    ForEach(ReadingStatus.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if let s = book.startedAt { LabeledContent("読み始め", value: s.formatted(date: .abbreviated, time: .omitted)) }
                if let f = book.finishedAt { LabeledContent("読了日", value: f.formatted(date: .abbreviated, time: .omitted)) }
            }
            if book.readingStatus == .reading {
                Section("進捗 \(Int(book.progress * 100))%") {
                    Slider(value: Binding(get: { Double(book.currentPage) },
                                          set: { book.currentPage = Int($0) }),
                           in: 0...Double(max(book.totalPages, 1)), step: 1)
                    HStack {
                        Text("\(book.currentPage)ページ")
                        Spacer()
                        ForEach([10, 30, 50], id: \.self) { n in
                            Button("+\(n)") {
                                book.currentPage = min(book.totalPages, book.currentPage + n)
                                if book.currentPage == book.totalPages { setStatus(.finished) }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
            if book.readingStatus == .finished {
                Section("評価") {
                    HStack {
                        ForEach(1...5, id: \.self) { i in
                            Image(systemName: i <= book.rating ? "star.fill" : "star")
                                .font(.title)
                                .foregroundStyle(.yellow)
                                .onTapGesture { book.rating = i }
                        }
                    }
                }
            }
            Section("感想・メモ") {
                TextField("印象に残ったこと", text: $book.review, axis: .vertical).lineLimit(4...20)
            }
        }
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setStatus(_ s: ReadingStatus) {
        book.status = s.rawValue
        switch s {
        case .wantToRead:
            book.startedAt = nil
            book.finishedAt = nil
        case .reading:
            if book.startedAt == nil { book.startedAt = .now }
            book.finishedAt = nil
        case .finished:
            if book.startedAt == nil { book.startedAt = .now }
            book.finishedAt = .now
            book.currentPage = book.totalPages
        }
    }
}

struct AddBookView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var title = ""
    @State private var author = ""
    @State private var pages = 300
    @State private var status: ReadingStatus = .reading

    var body: some View {
        NavigationStack {
            Form {
                TextField("タイトル", text: $title)
                TextField("著者", text: $author)
                Stepper("ページ数: \(pages)", value: $pages, in: 1...5000, step: 10)
                Picker("状態", selection: $status) {
                    ForEach(ReadingStatus.allCases) { Text($0.rawValue).tag($0) }
                }
            }
            .navigationTitle("本を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") {
                        let b = Book(title: title, author: author, totalPages: pages)
                        b.status = status.rawValue
                        if status != .wantToRead { b.startedAt = .now }
                        if status == .finished {
                            b.finishedAt = .now
                            b.currentPage = pages
                        }
                        context.insert(b)
                        dismiss()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }
}

struct MonthCount: Identifiable {
    let month: Date
    let books: Int
    let pages: Int
    var id: Date { month }
}

struct StatsView: View {
    @Query private var books: [Book]
    @AppStorage("yearlyGoal") private var goal = 24

    private var finished: [Book] { books.filter { $0.readingStatus == .finished } }

    private var thisYear: [Book] {
        finished.filter { Calendar.current.isDate($0.finishedAt ?? .distantPast, equalTo: .now, toGranularity: .year) }
    }

    private var monthly: [MonthCount] {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.year, .month], from: .now))!
        return (0..<12).reversed().map { off in
            let m = cal.date(byAdding: .month, value: -off, to: start)!
            let list = finished.filter { cal.isDate($0.finishedAt ?? .distantPast, equalTo: m, toGranularity: .month) }
            return MonthCount(month: m, books: list.count, pages: list.reduce(0) { $0 + $1.totalPages })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("今年の目標") {
                    HStack {
                        Gauge(value: Double(min(thisYear.count, goal)), in: 0...Double(max(goal, 1))) {
                            Text("冊")
                        } currentValueLabel: {
                            Text("\(thisYear.count)")
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(.green)
                        .scaleEffect(1.4)
                        .padding()
                        VStack(alignment: .leading) {
                            Text("\(thisYear.count) / \(goal) 冊").font(.title2.bold())
                            Stepper("目標", value: $goal, in: 1...365)
                        }
                    }
                }
                Section("月別の読了数 (過去12か月)") {
                    Chart(monthly) { m in
                        BarMark(x: .value("月", m.month, unit: .month), y: .value("冊", m.books))
                            .foregroundStyle(Color.green.gradient)
                    }
                    .frame(height: 200)
                }
                Section("トータル") {
                    LabeledContent("読了した本", value: "\(finished.count)冊")
                    LabeledContent("読んだページ", value: "\(finished.reduce(0) { $0 + $1.totalPages })ページ")
                    LabeledContent("平均評価", value: finished.isEmpty ? "-" : String(format: "%.1f", Double(finished.reduce(0) { $0 + $1.rating }) / Double(finished.count)))
                    LabeledContent("積読", value: "\(books.filter { $0.readingStatus == .wantToRead }.count)冊")
                }
            }
            .navigationTitle("記録")
        }
    }
}
