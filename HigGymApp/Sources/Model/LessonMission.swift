import SwiftUI

/// ① 써보기에서 학습자가 **실제로 한 일**. 예제 화면이 알리고, 레슨이 받아서 과제를 넘긴다.
///
/// 과제를 글로만 주면 학습자는 "다 해봤어요"를 누르고 지나간다 — 해봤는지 아닌지를 앱이 모른다.
/// 동작을 알아채야 진행도를 채울 수 있고, 진행도가 차야 손이 끝까지 가 본다.
enum LessonEvent: Hashable, Sendable {
    // 표본 앱(노트)
    case noteSaved, noteDeleted, composeOpened, composeClosed
    case sortTapped, editTapped
    case folderWork, folderPersonal
    case searchStarted, searchFound, searchCleared
    case noteOpened, noteClosed
    case copyAttempted, editorTyped

    // 표본 앱 밖의 화면 쌍
    case saveTapped, writeTapped
    case scrolledToBottom, scrolledToTop, scrolledFar
    case inboxOpened, itemMarkedRead, homeTabOpened
    case navSave, navPrint
    case locationTapped, lastTabOpened
    case cardTyped, leftCheckout, returnedToCheckout
    case paySheetOpened, quantityChanged, payTapped
    case renameTapped
}

/// 레슨의 과제 하나 — 토스트에 한 번에 하나씩 뜬다.
struct LessonMission: Sendable {
    let text: String
    /// 비어 있으면 눈으로 하는 과제다. 알아챌 동작이 없으니 학습자가 "했어요"로 넘긴다.
    let event: LessonEvent?
    /// 같은 동작을 몇 번 해야 넘어가는가 — "세 번 눌러보세요" 같은 과제.
    let count: Int

    static func act(_ text: String, _ event: LessonEvent, times: Int = 1) -> LessonMission {
        LessonMission(text: text, event: event, count: times)
    }

    static func look(_ text: String) -> LessonMission {
        LessonMission(text: text, event: nil, count: 1)
    }
}

/// 레슨 한 편의 과제 진행. 예제 화면들은 환경에서 이것을 꺼내 동작을 알린다.
///
/// 환경에 없으면(자료 탭·퀴즈에서 같은 화면을 열 때) 알림은 그냥 사라진다.
@MainActor
@Observable
final class LessonMissionTracker {
    let missions: [LessonMission]
    private(set) var index = 0
    private(set) var hits = 0

    init(missions: [LessonMission]) {
        self.missions = missions
    }

    var isFinished: Bool { index >= missions.count }
    var current: LessonMission? { missions.indices.contains(index) ? missions[index] : nil }

    /// 진행 막대 한 칸이 얼마나 찼는가.
    func fill(of position: Int) -> Double {
        if position < index { return 1 }
        guard position == index, let current else { return 0 }
        return Double(hits) / Double(max(current.count, 1))
    }

    /// 레슨 전체에서 얼마나 왔는가 — 떠 있는 버튼의 고리.
    var overall: Double {
        guard !missions.isEmpty else { return 1 }
        return missions.indices.map(fill(of:)).reduce(0, +) / Double(missions.count)
    }

    /// 지금 과제가 기다리는 동작만 받는다. 순서를 건너뛴 동작은 세지 않는다 —
    /// "시트를 연 **다음** 수량을 바꿔라" 같은 과제는 순서가 곧 조건이다.
    func receive(_ event: LessonEvent) {
        guard let current, current.event == event else { return }
        withAnimation(.snappy(duration: 0.25)) {
            hits += 1
            if hits >= current.count { advance() }
        }
    }

    /// 눈으로 하는 과제를 마쳤다고 하거나, 막힌 과제를 건너뛸 때.
    func confirm() {
        guard current != nil else { return }
        withAnimation(.snappy(duration: 0.25)) { advance() }
    }

    #if DEBUG
    /// 스크린샷 검증용 — 토스트의 중간 상태를 바로 띄운다.
    func jump(to index: Int, hits: Int) {
        self.index = min(max(index, 0), missions.count)
        self.hits = current.map { min(hits, $0.count - 1) } ?? 0
    }
    #endif

    private func advance() {
        index += 1
        hits = 0
    }
}

// MARK: - 스크롤을 동작으로 알리기

/// "끝까지 내려보세요" · "한참 아래로" 같은 과제를 위해 스크롤 위치를 사건으로 바꾼다.
private struct LessonScrollMarks: ViewModifier {
    @Environment(LessonMissionTracker.self) private var missions: LessonMissionTracker?

    struct Marks: Equatable {
        var top = true
        var far = false
        var bottom = false
    }

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: Marks.self) { geo in
            let y = geo.contentOffset.y + geo.contentInsets.top
            let end = geo.contentSize.height + geo.contentInsets.top + geo.contentInsets.bottom
                - geo.containerSize.height
            return Marks(top: y < 24, far: y > 700, bottom: end > 48 && y > end - 48)
        } action: { old, new in
            if new.top && !old.top { missions?.receive(.scrolledToTop) }
            if new.far && !old.far { missions?.receive(.scrolledFar) }
            if new.bottom && !old.bottom { missions?.receive(.scrolledToBottom) }
        }
    }
}

extension View {
    /// 레슨 과제가 스크롤 위치(맨 위 · 한참 아래 · 끝)를 알아챌 수 있게 한다.
    func lessonScrollMarks() -> some View { modifier(LessonScrollMarks()) }
}
