import SwiftUI
import UserNotifications

/// 정한 요일 · 시각에 다음 레슨으로 다시 부르는 알림, 기기 안에서만 예약한다(서버 없음). 무료 기능이라 요금제 게이트가 없다.
/// 본문은 예약할 때 다음 레슨(하다 만 레슨, 없으면 안 마친 첫 편)으로 만들고, 앱이 뒤로 갈 때 · 설정이 바뀔 때 다시 예약한다.
/// 다 마쳤으면 보내지 않는다. 누르면 그 레슨을 연다(IntentInbox → RootView).
enum ComebackReminder {
    static let onKey = "comeback.on"
    /// 자정부터 센 분.
    static let timeKey = "comeback.minutes"
    /// 울릴 요일. "2,4,6" (1 = 일요일 … 7 = 토요일).
    static let weekdaysKey = "comeback.weekdays"
    static let defaultMinutes = 20 * 60
    static let defaultWeekdays = "2,4,6"
    private static let idPrefix = "comeback."

    static func weekdays(_ raw: String) -> Set<Int> {
        Set(raw.split(separator: ",").compactMap { Int($0) }.filter { (1...7).contains($0) })
    }

    /// 다음에 울릴 시각. 요일이 비면 nil.
    static func nextFire(after now: Date, minutes: Int, weekdays: Set<Int>, calendar: Calendar = .current) -> Date? {
        weekdays.compactMap { day in
            calendar.nextDate(after: now, matching: DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: day),
                              matchingPolicy: .nextTime)
        }.min()
    }

    /// 켜져 있으면 다음 레슨으로 다시 예약하고, 꺼져 있으면 지운다.
    @MainActor static func refresh() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (1...7).map { idPrefix + "\($0)" })
        let defaults = UserDefaults.standard
        let notebook = NotebookStore.shared
        guard defaults.bool(forKey: onKey),
              notebook.completedCount < Lesson.all.count,
              let lesson = notebook.next else { return }
        let minutes = defaults.object(forKey: timeKey) as? Int ?? defaultMinutes
        let days = weekdays(defaults.string(forKey: weekdaysKey) ?? defaultWeekdays)

        let content = UNMutableNotificationContent()
        content.title = String(localized: "다음 레슨이 기다려요")
        content.body = String(localized: "\(lesson.number)편 「\(lesson.title)」부터 이어서 해 봐요.")
        content.sound = .default
        content.userInfo = ["open": "lesson"]

        for day in days {
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: day), repeats: true)
            center.add(UNNotificationRequest(identifier: idPrefix + "\(day)", content: content, trigger: trigger))
        }
    }
}

/// 알림을 누르면 다음 레슨을 연다. 앱이 앞에 있어도 배너를 보인다.
final class ComebackReminderDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ComebackReminderDelegate()

    /// 끝났다는 답(done)은 메인에서 부른다 — `async` 꼴은 메인 밖에서 답해 UIKit 이 앱을 멈춘다(알림을 누르면 꺼짐).
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping @Sendable () -> Void) {
        let opensLesson = response.notification.request.content.userInfo["open"] as? String == "lesson"
        Task { @MainActor in
            if opensLesson { IntentInbox.shared.pending = .resumeLesson }
            done()
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// 설정의 스위치 하나 + 요일 + 시각. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
struct ComebackReminderRows: View {
    let title: LocalizedStringKey
    @AppStorage(ComebackReminder.onKey) private var on = false
    @AppStorage(ComebackReminder.timeKey) private var minutes = ComebackReminder.defaultMinutes
    @AppStorage(ComebackReminder.weekdaysKey) private var weekdays = ComebackReminder.defaultWeekdays
    @State private var denied = false

    var body: some View {
        Toggle(title, isOn: $on)
            .onChange(of: on) { _, isOn in
                guard isOn else { return ComebackReminder.refresh() }
                Task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])) ?? false
                    denied = !granted
                    if !granted { on = false }
                    ComebackReminder.refresh()
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                denied = on && status == .denied
            }
        if on {
            weekdayPicker
            DatePicker("시간", selection: time, displayedComponents: .hourAndMinute)
        }
        if denied {
            Button("알림이 꺼져 있어요. 설정에서 켜 주세요.") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.footnote)
        }
    }

    /// 요일 일곱 개. 이름은 시스템이 그 언어로 준다.
    private var weekdayPicker: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let full = calendar.weekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        let chosen = ComebackReminder.weekdays(weekdays)
        return HStack(spacing: 6) {
            ForEach(order, id: \.self) { day in
                let isOn = chosen.contains(day)
                Button {
                    var next = chosen
                    if isOn { next.remove(day) } else { next.insert(day) }
                    weekdays = next.sorted().map(String.init).joined(separator: ",")
                    ComebackReminder.refresh()
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.secondary.opacity(0.15)),
                                    in: Capsule())
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(full[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            ComebackReminder.refresh()
        }
    }
}
