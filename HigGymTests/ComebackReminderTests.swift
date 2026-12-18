import Foundation
import Testing
@testable import HigGym

/// 레슨 알림은 고른 요일 가운데 가장 가까운 날, 정한 시각에 울린다.
struct ComebackReminderTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }

    @Test func 고른_요일_가운데_가장_가까운_날에_울린다() {
        // 2026-12-18 은 금요일(6). 월 · 수 · 금(2, 4, 6) 저녁 8시.
        let fridayNight = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 21))!
        let fridayMorning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 9))!
        let days = ComebackReminder.weekdays("2,4,6")
        #expect(ComebackReminder.nextFire(after: fridayMorning, minutes: 20 * 60, weekdays: days, calendar: calendar)
                == calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 20)))
        #expect(ComebackReminder.nextFire(after: fridayNight, minutes: 20 * 60, weekdays: days, calendar: calendar)
                == calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 20)))
    }

    @Test func 요일을_다_빼면_울리지_않는다() {
        #expect(ComebackReminder.nextFire(after: .now, minutes: 20 * 60, weekdays: [], calendar: calendar) == nil)
        #expect(ComebackReminder.weekdays("") == [])
    }
}
