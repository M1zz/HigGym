import Foundation
import WidgetKit

/// 홈 화면 위젯이 읽는 한 장. 앱이 쓰고(LessonSnapshot.save) 위젯은 그리기만 한다.
/// 레슨 제목은 앱에만 있는 콘텐츠 번역이라, 앱이 그 언어로 푼 글을 그대로 담는다.
struct LessonSnapshot: Codable, Equatable {
    /// 다 마쳤으면 nil.
    var title: String?
    var subtitle: String?
    var number: Int
    var done: Int
    var total: Int

    static let appGroup = "group.com.leeo.higgym"
    static let widgetKind = "NextLesson"
    /// 위젯을 누르면 이 주소로 앱이 열리고 다음 레슨이 뜬다.
    static let url = URL(string: "com.leeo.higgym://lesson")!
    private static let key = "lesson.snapshot"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func load() -> LessonSnapshot? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(LessonSnapshot.self, from: $0) }
    }

    /// 바뀌었을 때만 쓰고 위젯을 다시 그린다.
    func save() {
        guard self != Self.load(), let data = try? JSONEncoder().encode(self) else { return }
        Self.defaults?.set(data, forKey: Self.key)
        WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
    }
}
