//
//  HigGymIntents.swift
//  HigGym
//
//  단축어 · Spotlight · Siri 에서 여는 앱의 핵심 동작 두 가지.
//  인텐트는 앱을 앞으로 띄우고 요청만 IntentInbox 에 남긴다. 화면 이동은 RootView 가 한다
//  (인텐트가 화면 상태를 직접 만지면 앱이 막 켜지는 중일 때 요청이 사라진다).
//  레슨마다 쓴 노트는 Spotlight 에 싣는다. 누르면 노트 탭이 열린다.
//
//  앱을 열지 않고 답하는 것 두 가지:
//  "앱 디자인 실습 다음 레슨 뭐야" → 다음 레슨(LessonEntity, 글로 넘어간다)
//  "앱 디자인 실습에 배운 점 남겨줘" → 레슨의 '배운 것' 에 한 줄을 더한다(다른 앱의 글을 받는다).
//  Pro 로 잠긴 레슨에는 쓰지 않는다: 앱에서 열 수 없는 레슨이기 때문이다.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import Observation

/// 단축어가 남긴 요청을 화면이 꺼내 갈 때까지 들고 있는 우편함.
@MainActor
@Observable
final class IntentInbox {
    enum Request: Equatable {
        /// 멈춘 레슨(없으면 다음 편)을 바로 연다.
        case resumeLesson
        /// 학습 노트 탭을 연다.
        case openNotebook
    }

    static let shared = IntentInbox()
    var pending: Request?
}

struct ResumeLessonIntent: AppIntent {
    static let title: LocalizedStringResource = "이어서 학습하기"
    static let description = IntentDescription("멈춘 레슨을 그 단계부터 엽니다. 다 마친 편이면 다음 편을 엽니다.")
    static let supportedModes: IntentModes = .foreground

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.shared.pending = .resumeLesson
        return .result()
    }
}

struct OpenNotebookIntent: AppIntent {
    static let title: LocalizedStringResource = "학습 노트 열기"
    static let description = IntentDescription("레슨에서 직접 쓴 글을 모아 둔 노트를 엽니다.")
    static let supportedModes: IntentModes = .foreground

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.shared.pending = .openNotebook
        return .result()
    }
}

// MARK: - 노트

/// 레슨 하나에 학습자가 쓴 노트. id 는 레슨 id 다.
struct NoteEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "학습 노트")
    static let defaultQuery = NoteQuery()

    let id: String
    let lessonTitle: String
    let text: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(lessonTitle)", subtitle: "\(String(text.prefix(80)))")
    }

    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = text
        return set
    }

    /// 글을 쓴 레슨만, 레슨 순서대로.
    @MainActor
    static func written() -> [NoteEntity] {
        let notebook = NotebookStore.shared
        return Lesson.all.compactMap { lesson in
            let note = notebook.note(for: lesson)
            guard !note.isEmpty else { return nil }
            let text = [note.impression, note.takeaway].filter { !$0.isEmpty }.joined(separator: "\n")
            return NoteEntity(id: lesson.id, lessonTitle: "\(lesson.number). \(lesson.title)", text: text)
        }
    }
}

struct NoteQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [NoteEntity] {
        let wanted = Set(identifiers)
        return await NoteEntity.written().filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [NoteEntity] {
        await NoteEntity.written().filter {
            $0.lessonTitle.localizedCaseInsensitiveContains(string) || $0.text.localizedCaseInsensitiveContains(string)
        }
    }

    func suggestedEntities() async throws -> [NoteEntity] {
        await NoteEntity.written()
    }

    /// Spotlight 에 싣는 노트를 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    static func reindex() async {
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: NoteEntity.self)
        try? await index.indexAppEntities(await NoteEntity.written())
    }
}

/// 노트를 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenNoteIntent: OpenIntent {
    static let title: LocalizedStringResource = "노트 열기"
    static let description = IntentDescription("레슨에서 쓴 노트를 노트 탭에서 엽니다.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "레슨 노트", description: "열어 볼 레슨의 노트")
    var target: NoteEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.shared.pending = .openNotebook
        return .result()
    }
}

/// 노트를 글로 넘긴다: "레슨 제목" 과 쓴 글.
extension NoteEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { "\($0.lessonTitle)\n\($0.text)" }
    }
}

// MARK: - 레슨

/// 레슨 한 편. id 는 레슨 id 다.
struct LessonEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "레슨")
    static let defaultQuery = LessonQuery()

    let id: String
    let number: Int
    let title: String
    let subtitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(number). \(title)", subtitle: "\(subtitle)")
    }

    @MainActor
    init(_ lesson: Lesson) {
        id = lesson.id
        number = lesson.number
        title = lesson.title
        subtitle = lesson.subtitle
    }

    @MainActor
    var lesson: Lesson? { Lesson.all.first { $0.id == id } }
}

extension LessonEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { "\($0.number). \($0.title)\n\($0.subtitle)" }
    }
}

struct LessonQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [LessonEntity] {
        let wanted = Set(identifiers)
        return await MainActor.run { Lesson.all.filter { wanted.contains($0.id) }.map(LessonEntity.init) }
    }

    func entities(matching string: String) async throws -> [LessonEntity] {
        await MainActor.run {
            Lesson.all
                .filter { $0.title.localizedCaseInsensitiveContains(string) || "\($0.number)" == string }
                .map(LessonEntity.init)
        }
    }

    /// 다음 레슨을 맨 앞에, 그다음 순서대로.
    func suggestedEntities() async throws -> [LessonEntity] {
        await MainActor.run {
            let next = NotebookStore.shared.next
            let rest = Lesson.all.filter { $0.id != next?.id }
            return ([next].compactMap { $0 } + rest).map(LessonEntity.init)
        }
    }
}

/// "다음 레슨 뭐야": 하다 만 레슨, 없으면 아직 안 마친 첫 편.
struct NextLessonIntent: AppIntent {
    static let title: LocalizedStringResource = "다음 레슨"
    static let description = IntentDescription("다음에 할 레슨을 알려 줍니다. 하다 만 레슨이 있으면 그 레슨입니다.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<LessonEntity> & ProvidesDialog {
        let notebook = NotebookStore.shared
        guard let lesson = notebook.next else { throw LessonIntentError.noLesson }
        let entity = LessonEntity(lesson)
        if notebook.completedCount == Lesson.all.count {
            return .result(value: entity, dialog: "레슨 \(Lesson.all.count)편을 모두 마쳤어요.")
        }
        if !HigGymPro.shared.allows(.lesson(id: lesson.id)) {
            return .result(value: entity, dialog: "다음은 \(lesson.number)편 「\(lesson.title)」이에요. 이 레슨은 Pro에서 열려요.")
        }
        return .result(value: entity, dialog: "다음은 \(lesson.number)편 「\(lesson.title)」이에요.")
    }
}

/// 배운 것에 한 줄. 레슨을 고르지 않으면 다음 레슨(하다 만 레슨)에 남긴다.
struct SaveTakeawayIntent: AppIntent {
    static let title: LocalizedStringResource = "배운 점 남기기"
    static let description = IntentDescription("레슨의 '배운 것' 에 한 줄을 더합니다. 이미 쓴 글은 그대로 두고 아래에 붙입니다.")
    /// 학습자가 쓴 글이라 잠긴 폰에서는 쓰지 않는다.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "배운 것", requestValueDialog: "무엇을 배웠나요?")
    var text: String

    @Parameter(title: "레슨", description: "비워 두면 다음 레슨(하다 만 레슨)")
    var lesson: LessonEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$lesson)에 \(\.$text) 남기기")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<NoteEntity> & ProvidesDialog {
        let notebook = NotebookStore.shared
        guard let target = lesson?.lesson ?? notebook.next else { throw LessonIntentError.noLesson }
        // 앱에서 열 수 없는 레슨에는 쓰지 않는다 (Pro 를 건너뛰는 길이 되면 안 된다).
        guard HigGymPro.shared.allows(.lesson(id: target.id)) else { throw LessonIntentError.needsPro }
        guard notebook.addTakeaway(text, for: target) else { throw $text.needsValueError("무엇을 배웠나요?") }
        let saved = NoteEntity.written().first { $0.id == target.id }
            ?? NoteEntity(id: target.id, lessonTitle: "\(target.number). \(target.title)", text: text)
        return .result(value: saved, dialog: "\(target.number)편 「\(target.title)」에 배운 것을 남겼어요.")
    }
}

enum LessonIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noLesson
    case needsPro

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noLesson: "레슨을 찾지 못했어요."
        case .needsPro: "이 레슨은 Pro에서 열려요. 앱에서 확인해 주세요."
        }
    }
}

// MARK: - Siri 문구

struct HigGymShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ResumeLessonIntent(),
            phrases: [
                "\(.applicationName)에서 하던 레슨 이어서 할래",
                "\(.applicationName)에서 이어서 학습하기",
                "\(.applicationName) 이어서 하기",
            ],
            shortTitle: "이어서 학습하기",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: OpenNotebookIntent(),
            phrases: [
                "\(.applicationName)에서 학습 노트 열어 줘",
                "\(.applicationName) 노트 열기",
                "\(.applicationName)에서 학습 노트 보기",
            ],
            shortTitle: "학습 노트",
            systemImageName: "text.book.closed.fill"
        )
        AppShortcut(
            intent: NextLessonIntent(),
            phrases: [
                "\(.applicationName) 다음 레슨 알려 줘",
                "\(.applicationName) 다음 레슨 뭐야",
                "\(.applicationName)에서 다음 레슨 알려줘",
            ],
            shortTitle: "다음 레슨",
            systemImageName: "forward.fill"
        )
        AppShortcut(
            intent: SaveTakeawayIntent(),
            phrases: [
                "\(.applicationName)에 배운 점 적어 줘",
                "\(.applicationName)에 배운 점 남겨줘",
                "\(.applicationName)에 \(\.$lesson) 배운 점 남겨줘",
            ],
            shortTitle: "배운 점 남기기",
            systemImageName: "square.and.pencil"
        )
    }
}
