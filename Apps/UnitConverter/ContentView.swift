import SwiftUI

struct ContentView: View {
    @State private var selection: UnitCategory? = UnitCategory.all.first
    @State private var visibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            List(UnitCategory.all, selection: $selection) { category in
                NavigationLink(value: category) {
                    Label {
                        Text(category.name)
                    } icon: {
                        Image(systemName: category.icon)
                            .foregroundStyle(category.color)
                    }
                }
            }
            .navigationTitle("単位変換")
        } detail: {
            if let selection {
                ConverterView(category: selection)
                    .id(selection.id)
            } else {
                ContentUnavailableView("カテゴリを選んでね", systemImage: "arrow.left.arrow.right")
            }
        }
    }
}

struct ConverterView: View {
    let category: UnitCategory
    @State private var input = "1"
    @State private var from: UnitOption
    @State private var to: UnitOption
    @FocusState private var focused: Bool

    init(category: UnitCategory) {
        self.category = category
        _from = State(initialValue: category.units[min(2, category.units.count - 1)])
        _to = State(initialValue: category.units[min(3, category.units.count - 1)])
    }

    private var value: Double? { Double(input.replacingOccurrences(of: ",", with: "")) }

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("値", text: $input)
                        .keyboardType(.decimalPad)
                        .font(.system(.largeTitle, design: .rounded).bold())
                        .focused($focused)
                    if category.name == "温度" {
                        Button("±") {
                            if input.hasPrefix("-") { input.removeFirst() } else { input = "-" + input }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Picker("変換元", selection: $from) {
                    ForEach(category.units) { Text($0.name).tag($0) }
                }
                HStack {
                    Spacer()
                    Button {
                        withAnimation {
                            let tmp = from
                            from = to
                            to = tmp
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle.fill")
                            .font(.title)
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                }
                Picker("変換先", selection: $to) {
                    ForEach(category.units) { Text($0.name).tag($0) }
                }
            }

            Section("結果") {
                if let value {
                    let result = convert(value, from: from.unit, to: to.unit)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(format(result))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(category.color)
                            .textSelection(.enabled)
                            .minimumScaleFactor(0.4)
                            .lineLimit(1)
                        Text(to.name).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                    Button("結果をコピー", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = format(result)
                    }
                } else {
                    Text("数値を入力してね").foregroundStyle(.secondary)
                }
            }

            if let value {
                Section("すべての単位") {
                    ForEach(category.units) { option in
                        HStack {
                            Text(option.name)
                            Spacer()
                            Text(format(convert(value, from: from.unit, to: option.unit)))
                                .monospacedDigit()
                                .foregroundStyle(option == from ? Color.secondary : Color.primary)
                        }
                    }
                }
            }
        }
        .navigationTitle(category.name)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完了") { focused = false }
            }
        }
    }
}
