import SwiftUI

@main
struct WorldClockApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct City: Identifiable, Hashable, Codable {
    let name: String
    let zone: String
    var id: String { zone + name }
    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .current }

    static let presets: [City] = [
        City(name: "東京", zone: "Asia/Tokyo"),
        City(name: "ソウル", zone: "Asia/Seoul"),
        City(name: "北京", zone: "Asia/Shanghai"),
        City(name: "シンガポール", zone: "Asia/Singapore"),
        City(name: "バンコク", zone: "Asia/Bangkok"),
        City(name: "ニューデリー", zone: "Asia/Kolkata"),
        City(name: "ドバイ", zone: "Asia/Dubai"),
        City(name: "モスクワ", zone: "Europe/Moscow"),
        City(name: "パリ", zone: "Europe/Paris"),
        City(name: "ロンドン", zone: "Europe/London"),
        City(name: "ニューヨーク", zone: "America/New_York"),
        City(name: "シカゴ", zone: "America/Chicago"),
        City(name: "ロサンゼルス", zone: "America/Los_Angeles"),
        City(name: "ホノルル", zone: "Pacific/Honolulu"),
        City(name: "サンパウロ", zone: "America/Sao_Paulo"),
        City(name: "シドニー", zone: "Australia/Sydney"),
        City(name: "オークランド", zone: "Pacific/Auckland"),
        City(name: "カイロ", zone: "Africa/Cairo"),
    ]

    static func fromIdentifier(_ id: String) -> City {
        City(name: id.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? id, zone: id)
    }
}

struct ContentView: View {
    @AppStorage("cities") private var citiesData = Data()
    @State private var offsetHours = 0.0
    @State private var showingAdd = false
    @State private var analog = true

    private var cities: [City] {
        (try? JSONDecoder().decode([City].self, from: citiesData))
            ?? [City.presets[0], City.presets[10], City.presets[9], City.presets[12]]
    }

    private func save(_ list: [City]) {
        citiesData = (try? JSONEncoder().encode(list)) ?? Data()
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let date = ctx.date.addingTimeInterval(offsetHours * 3600)
                List {
                    Section {
                        VStack(alignment: .leading) {
                            HStack {
                                Text("時間をずらす (会議プランナー)").font(.subheadline)
                                Spacer()
                                Text(offsetHours == 0 ? "現在" : String(format: "%+.1f 時間", offsetHours))
                                    .font(.subheadline.monospacedDigit().bold())
                                    .foregroundStyle(offsetHours == 0 ? Color.secondary : Color.orange)
                            }
                            Slider(value: $offsetHours, in: -24...24, step: 0.5)
                            if offsetHours != 0 {
                                Button("現在時刻に戻す") { withAnimation { offsetHours = 0 } }
                                    .font(.caption)
                            }
                        }
                    }
                    Section {
                        ForEach(cities) { city in
                            CityRow(city: city, date: date, analog: analog)
                        }
                        .onDelete { offsets in
                            var list = cities
                            list.remove(atOffsets: offsets)
                            save(list)
                        }
                        .onMove { from, to in
                            var list = cities
                            list.move(fromOffsets: from, toOffset: to)
                            save(list)
                        }
                    }
                }
            }
            .navigationTitle("世界時計")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Toggle(isOn: $analog) { Image(systemName: "clock") }
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddCityView { city in
                    var list = cities
                    if !list.contains(city) { list.append(city) }
                    save(list)
                }
            }
        }
    }
}

struct CityRow: View {
    let city: City
    let date: Date
    let analog: Bool

    private var components: DateComponents {
        var cal = Calendar.current
        cal.timeZone = city.timeZone
        return cal.dateComponents([.hour, .minute, .second, .day], from: date)
    }

    private var relativeDay: String {
        var cal = Calendar.current
        let localDay = cal.component(.day, from: date)
        cal.timeZone = city.timeZone
        let cityDay = cal.component(.day, from: date)
        if cityDay == localDay { return "今日" }
        let diff = city.timeZone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)
        return diff > 0 ? "明日" : "昨日"
    }

    private var offsetText: String {
        let diff = Double(city.timeZone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)) / 3600
        if diff == 0 { return "時差なし" }
        return diff == diff.rounded() ? String(format: "%+d時間", Int(diff)) : String(format: "%+.1f時間", diff)
    }

    private var isNight: Bool {
        let h = components.hour ?? 12
        return h < 6 || h >= 19
    }

    private var isWorkingHours: Bool {
        let h = components.hour ?? 0
        return h >= 9 && h < 18
    }

    var body: some View {
        HStack(spacing: 16) {
            if analog {
                AnalogClock(hour: components.hour ?? 0, minute: components.minute ?? 0, second: components.second ?? 0, night: isNight)
                    .frame(width: 64, height: 64)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(city.name).font(.title3.bold())
                    Image(systemName: isNight ? "moon.stars.fill" : "sun.max.fill")
                        .foregroundStyle(isNight ? Color.indigo : Color.orange)
                        .font(.caption)
                    if isWorkingHours {
                        Text("営業時間").font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.green.opacity(0.2), in: Capsule())
                    }
                }
                Text("\(relativeDay)、\(offsetText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: city.timeZone)))
                .font(.system(size: 34, weight: .light, design: .rounded))
                .monospacedDigit()
        }
        .padding(.vertical, 4)
    }
}

struct AnalogClock: View {
    let hour: Int
    let minute: Int
    let second: Int
    let night: Bool

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            ctx.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: size.width, height: size.height)),
                     with: .color(night ? Color(white: 0.15) : Color(white: 0.95)))
            let fg: Color = night ? .white : .black
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi
                var p = Path()
                p.move(to: CGPoint(x: c.x + (r - 6) * sin(a), y: c.y - (r - 6) * cos(a)))
                p.addLine(to: CGPoint(x: c.x + (r - 2) * sin(a), y: c.y - (r - 2) * cos(a)))
                ctx.stroke(p, with: .color(fg.opacity(0.6)), lineWidth: 1.5)
            }
            func hand(_ angle: Double, _ length: Double, _ width: Double, _ color: Color) {
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + length * sin(angle), y: c.y - length * cos(angle)))
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            let h = (Double(hour % 12) + Double(minute) / 60) / 12 * 2 * .pi
            let m = (Double(minute) + Double(second) / 60) / 60 * 2 * .pi
            let s = Double(second) / 60 * 2 * .pi
            hand(h, r * 0.5, 3, fg)
            hand(m, r * 0.75, 2, fg)
            hand(s, r * 0.85, 1, .orange)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.5, y: c.y - 2.5, width: 5, height: 5)), with: .color(.orange))
        }
    }
}

struct AddCityView: View {
    let onAdd: (City) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var results: [City] {
        let presets = City.presets.filter { search.isEmpty || $0.name.contains(search) || $0.zone.localizedCaseInsensitiveContains(search) }
        guard !search.isEmpty else { return presets }
        let others = TimeZone.knownTimeZoneIdentifiers
            .filter { $0.localizedCaseInsensitiveContains(search) }
            .map(City.fromIdentifier)
        return presets + others.filter { o in !presets.contains { $0.zone == o.zone } }
    }

    var body: some View {
        NavigationStack {
            List(results) { city in
                Button {
                    onAdd(city)
                    dismiss()
                } label: {
                    HStack {
                        Text(city.name)
                        Spacer()
                        Text(city.zone).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $search, prompt: "都市名・タイムゾーン")
            .navigationTitle("都市を追加")
            .toolbar {
                Button("閉じる") { dismiss() }
            }
        }
    }
}
