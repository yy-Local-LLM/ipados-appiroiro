import SwiftUI
import SwiftData
import PhotosUI
import UserNotifications

@main
struct PlantCareApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        }
        .modelContainer(for: Plant.self)
    }
}

@Model
final class Plant {
    var uid: UUID
    var name: String
    var species: String
    var intervalDays: Int
    var lastWatered: Date
    var history: [Date]
    var location: String
    var note: String
    @Attribute(.externalStorage) var photo: Data?

    init(name: String, species: String = "", intervalDays: Int = 3, location: String = "リビング") {
        self.uid = UUID()
        self.name = name
        self.species = species
        self.intervalDays = intervalDays
        self.lastWatered = .now
        self.history = [.now]
        self.location = location
        self.note = ""
    }

    var nextWatering: Date {
        Calendar.current.date(byAdding: .day, value: intervalDays, to: Calendar.current.startOfDay(for: lastWatered))!
    }

    var daysLeft: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: nextWatering).day ?? 0
    }

    /// 0 (水やり直後) 〜 1 (水やり時期)
    var thirst: Double {
        let total = Double(intervalDays * 86400)
        return min(1, max(0, Date().timeIntervalSince(lastWatered) / total))
    }

    func water() {
        lastWatered = .now
        history.append(.now)
        schedule()
    }

    func schedule() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [uid.uuidString])
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: nextWatering)
        comps.hour = 8
        let content = UNMutableNotificationContent()
        content.title = "💧 \(name) に水やりの時間です"
        content.body = "前回から\(intervalDays)日たったよ"
        content.sound = .default
        center.add(UNNotificationRequest(identifier: uid.uuidString, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
    }
}

struct PlantPreset {
    let species: String
    let days: Int
    static let all = [
        PlantPreset(species: "モンステラ", days: 5), PlantPreset(species: "ポトス", days: 4),
        PlantPreset(species: "サボテン", days: 14), PlantPreset(species: "多肉植物", days: 10),
        PlantPreset(species: "パキラ", days: 6), PlantPreset(species: "ガジュマル", days: 5),
        PlantPreset(species: "ハーブ (バジル等)", days: 2), PlantPreset(species: "観葉植物 (一般)", days: 4),
        PlantPreset(species: "サンスベリア", days: 14), PlantPreset(species: "トマト", days: 1),
    ]
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Plant.lastWatered) private var plants: [Plant]
    @State private var editing: Plant?
    @State private var showingNew = false
    @State private var wateredTrigger = 0

    private var sorted: [Plant] { plants.sorted { $0.daysLeft < $1.daysLeft } }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 16)], spacing: 16) {
                    ForEach(sorted) { plant in
                        PlantCard(plant: plant) {
                            withAnimation(.bouncy) { plant.water() }
                            wateredTrigger += 1
                        }
                        .onTapGesture { editing = plant }
                        .contextMenu {
                            Button("削除", systemImage: "trash", role: .destructive) {
                                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [plant.uid.uuidString])
                                context.delete(plant)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color.green.opacity(0.06).ignoresSafeArea())
            .overlay {
                if plants.isEmpty {
                    ContentUnavailableView("植物を登録しよう", systemImage: "leaf",
                                           description: Text("水やりのタイミングを通知でお知らせするよ"))
                }
            }
            .navigationTitle("水やり帳")
            .toolbar {
                Button { showingNew = true } label: { Label("追加", systemImage: "plus") }
            }
            .sensoryFeedback(.success, trigger: wateredTrigger)
            .sheet(isPresented: $showingNew) { PlantEditor(plant: nil) }
            .sheet(item: $editing) { PlantEditor(plant: $0) }
        }
    }
}

struct PlantCard: View {
    let plant: Plant
    let onWater: () -> Void

    private var statusColor: Color {
        plant.daysLeft <= 0 ? .red : plant.daysLeft == 1 ? .orange : .green
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let data = plant.photo, let ui = UIImage(data: data) {
                        Image(uiImage: ui).resizable().scaledToFill()
                    } else {
                        Text("🪴").font(.system(size: 64))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.green.opacity(0.12))
                    }
                }
                .frame(height: 130)
                .frame(maxWidth: .infinity)
                .clipped()
                WaterDrop(level: 1 - plant.thirst)
                    .frame(width: 30, height: 40)
                    .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            Text(plant.name).font(.headline)
            Text(plant.species.isEmpty ? plant.location : "\(plant.species) ・ \(plant.location)")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            HStack {
                Text(plant.daysLeft <= 0 ? "今日あげてね！" : "あと\(plant.daysLeft)日")
                    .font(.subheadline.bold())
                    .foregroundStyle(statusColor)
                Spacer()
                Button(action: onWater) {
                    Image(systemName: "drop.fill")
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Color.blue.gradient, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }
}

struct WaterDrop: View {
    let level: Double

    var body: some View {
        ZStack(alignment: .bottom) {
            Image(systemName: "drop.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.white.opacity(0.8))
            Image(systemName: "drop.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(.blue)
                .mask(alignment: .bottom) {
                    GeometryReader { geo in
                        Rectangle()
                            .frame(height: geo.size.height * level)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
        }
        .shadow(radius: 2)
    }
}

struct PlantEditor: View {
    let plant: Plant?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var species = ""
    @State private var interval = 3
    @State private var location = "リビング"
    @State private var note = ""
    @State private var photo: Data?
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        HStack {
                            if let photo, let ui = UIImage(data: photo) {
                                Image(uiImage: ui).resizable().scaledToFill().frame(width: 60, height: 60).clipShape(Circle())
                            } else {
                                Text("🪴").font(.largeTitle).frame(width: 60, height: 60).background(Color.green.opacity(0.15), in: Circle())
                            }
                            Text("写真を選ぶ")
                        }
                    }
                    TextField("名前 (例: モンちゃん)", text: $name)
                    TextField("種類", text: $species)
                    Menu("種類からおすすめ間隔を設定") {
                        ForEach(PlantPreset.all, id: \.species) { p in
                            Button("\(p.species) (\(p.days)日ごと)") {
                                species = p.species
                                interval = p.days
                            }
                        }
                    }
                    Stepper("水やり間隔: \(interval)日ごと", value: $interval, in: 1...60)
                    Picker("置き場所", selection: $location) {
                        ForEach(["リビング", "寝室", "キッチン", "ベランダ", "玄関", "庭", "オフィス"], id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("メモ") {
                    TextField("肥料・日当たりなど", text: $note, axis: .vertical)
                }
                if let plant {
                    Section("水やり履歴") {
                        ForEach(plant.history.sorted(by: >).prefix(10), id: \.self) { d in
                            Text(d.formatted(date: .abbreviated, time: .shortened))
                        }
                    }
                }
            }
            .navigationTitle(plant == nil ? "植物を追加" : "編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.disabled(name.isEmpty)
                }
            }
            .onAppear {
                guard let plant else { return }
                name = plant.name
                species = plant.species
                interval = plant.intervalDays
                location = plant.location
                note = plant.note
                photo = plant.photo
            }
            .onChange(of: photoItem) { _, item in
                Task { @MainActor in
                    if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                        photo = ui.jpegData(compressionQuality: 0.6)
                    }
                }
            }
        }
    }

    private func save() {
        let target = plant ?? {
            let p = Plant(name: name)
            context.insert(p)
            return p
        }()
        target.name = name
        target.species = species
        target.intervalDays = interval
        target.location = location
        target.note = note
        target.photo = photo
        target.schedule()
        dismiss()
    }
}
