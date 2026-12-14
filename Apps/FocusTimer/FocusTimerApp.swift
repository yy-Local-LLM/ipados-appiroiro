import SwiftUI
import UserNotifications

@main
struct FocusTimerApp: App {
    @State private var model = PomodoroModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .task {
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                }
        }
    }
}

enum Phase: String, CaseIterable {
    case focus, shortBreak, longBreak

    var title: String {
        switch self {
        case .focus: "集中"
        case .shortBreak: "小休憩"
        case .longBreak: "長休憩"
        }
    }

    var color: Color {
        switch self {
        case .focus: .red
        case .shortBreak: .teal
        case .longBreak: .indigo
        }
    }

    var symbol: String {
        switch self {
        case .focus: "brain.head.profile"
        case .shortBreak: "cup.and.saucer.fill"
        case .longBreak: "sofa.fill"
        }
    }
}

@Observable
final class PomodoroModel {
    // 設定
    var focusMinutes: Int
    var shortBreakMinutes: Int
    var longBreakMinutes: Int
    var sessionsBeforeLong: Int
    var autoStart: Bool

    // 状態
    var phase: Phase = .focus
    var isRunning = false
    var remaining: TimeInterval
    var completedInSet = 0
    private var endDate: Date?

    // 統計 (yyyy-MM-dd -> 完了数)
    var history: [String: Int]

    private let defaults = UserDefaults.standard
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    init() {
        let d = UserDefaults.standard
        focusMinutes = d.object(forKey: "focus") as? Int ?? 25
        shortBreakMinutes = d.object(forKey: "short") as? Int ?? 5
        longBreakMinutes = d.object(forKey: "long") as? Int ?? 15
        sessionsBeforeLong = d.object(forKey: "sets") as? Int ?? 4
        autoStart = d.bool(forKey: "autoStart")
        history = d.dictionary(forKey: "history") as? [String: Int] ?? [:]
        remaining = TimeInterval((d.object(forKey: "focus") as? Int ?? 25) * 60)
    }

    func saveSettings() {
        defaults.set(focusMinutes, forKey: "focus")
        defaults.set(shortBreakMinutes, forKey: "short")
        defaults.set(longBreakMinutes, forKey: "long")
        defaults.set(sessionsBeforeLong, forKey: "sets")
        defaults.set(autoStart, forKey: "autoStart")
        if !isRunning { remaining = duration(of: phase) }
    }

    func duration(of phase: Phase) -> TimeInterval {
        switch phase {
        case .focus: TimeInterval(focusMinutes * 60)
        case .shortBreak: TimeInterval(shortBreakMinutes * 60)
        case .longBreak: TimeInterval(longBreakMinutes * 60)
        }
    }

    var progress: Double {
        let total = duration(of: phase)
        guard total > 0 else { return 0 }
        return 1 - remaining / total
    }

    var timeText: String {
        let secs = max(0, Int(remaining.rounded(.up)))
        return String(format: "%02d:%02d", secs / 60, secs % 60)
    }

    var todayCount: Int { history[Self.dayFormatter.string(from: .now)] ?? 0 }

    func count(on date: Date) -> Int { history[Self.dayFormatter.string(from: date)] ?? 0 }

    func start() {
        endDate = Date().addingTimeInterval(remaining)
        isRunning = true
        scheduleNotification()
    }

    func pause() {
        tick()
        endDate = nil
        isRunning = false
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func reset() {
        pause()
        remaining = duration(of: phase)
    }

    func skip() {
        advance(completed: false)
    }

    func tick() {
        guard isRunning, let endDate else { return }
        remaining = endDate.timeIntervalSinceNow
        if remaining <= 0 {
            advance(completed: true)
        }
    }

    private func advance(completed: Bool) {
        if phase == .focus {
            if completed {
                let key = Self.dayFormatter.string(from: .now)
                history[key, default: 0] += 1
                defaults.set(history, forKey: "history")
            }
            completedInSet += 1
            phase = completedInSet >= sessionsBeforeLong ? .longBreak : .shortBreak
            if phase == .longBreak { completedInSet = 0 }
        } else {
            phase = .focus
        }
        remaining = duration(of: phase)
        isRunning = false
        endDate = nil
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        if autoStart { start() }
    }

    private func scheduleNotification() {
        let content = UNMutableNotificationContent()
        content.title = phase == .focus ? "集中タイム終了！" : "休憩終了！"
        content.body = phase == .focus ? "おつかれさま。少し休憩しよう ☕️" : "次の集中を始めよう 🔥"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, remaining), repeats: false)
        let request = UNNotificationRequest(identifier: "pomodoro", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
