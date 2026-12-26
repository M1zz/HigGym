//
//  HigGymRoadmap.swift
//  HigGym
//
//  **앞으로 만들 것**의 원본. 설정 ▸ 앞으로 만들 기능(`LeeoRoadmapView`)이 이 목록을 그대로 보여 준다.
//
//  ⚠️ 개발하다 "이건 다음에" 가 생기면 **여기에 한 줄을 더한다.** 코드의 TODO 주석으로만 남기지 않는다.
//     - 새 항목: `.planned`. 손대기 시작하면 `.building`. 내보내면 `.shipped("1.2.0")`.
//     - id 는 한 번 정하면 바꾸지 않는다(문구는 바꿔도 된다).
//     - 문구는 사용자 말로 쓴다(내부 이름 · 기술 용어 금지). 키는 한국어 문구이고, 번역은 Localizable.xcstrings 에
//       앱의 모든 언어(deploy.env 의 LOCALES)로 넣는다. 빠지면 ServiceTests 의 로드맵 시험이 잡는다.
//     - 사용자에게 보일 만한 것만 적는다. 리팩터링 · 시험 · 빌드 설정은 `.sprintcommander/tasks.json` 의 몫이다.
//

import SwiftUI
import LeeoKit

extension HigGymSpec {
    static var roadmap: [LeeoRoadmapItem] { roadmap(in: .main) }

    /// 언어 묶음을 받아 그 언어로 만든다. 시험이 모든 언어에서 한국어가 새지 않는지 본다.
    static func roadmap(in bundle: Bundle) -> [LeeoRoadmapItem] {[
        // MARK: 만들고 있어요
        .init(id: "gift", status: .building,
              title: NSLocalizedString("Pro 선물하기", bundle: bundle, comment: "Roadmap item: gift"),
              detail: NSLocalizedString("친구나 동료에게 Pro 를 선물할 수 있어요.", bundle: bundle, comment: "Roadmap item detail: gift")),
        // MARK: 다음에 만들어요
        .init(id: "a11y.voiceover", status: .building,
              title: NSLocalizedString("VoiceOver로 더 편하게", bundle: bundle, comment: "Roadmap item: a11y.voiceover"),
              detail: NSLocalizedString("화면 읽기 기능이 실습 화면과 단추를 빠짐없이, 알맞은 순서로 읽어 줘요.", bundle: bundle, comment: "Roadmap item detail: a11y.voiceover")),
        .init(id: "a11y.largetext", status: .building,
              title: NSLocalizedString("큰 글씨에 맞춘 화면", bundle: bundle, comment: "Roadmap item: a11y.largetext"),
              detail: NSLocalizedString("글자 크기를 키워도 잘리지 않고 보기 좋게 다시 배치돼요.", bundle: bundle, comment: "Roadmap item detail: a11y.largetext")),
        .init(id: "a11y.contrast", status: .shipped("1.0.3"),
              title: NSLocalizedString("보기 편한 색과 대비", bundle: bundle, comment: "Roadmap item: a11y.contrast"),
              detail: NSLocalizedString("대비를 높이거나 색을 구별하기 어려워도 내용을 알아볼 수 있어요.", bundle: bundle, comment: "Roadmap item detail: a11y.contrast")),
        .init(id: "a11y.motion", status: .shipped("1.0.3"),
              title: NSLocalizedString("움직임 줄이기", bundle: bundle, comment: "Roadmap item: a11y.motion"),
              detail: NSLocalizedString("움직임 줄이기를 켜면 화면 효과가 차분해져요.", bundle: bundle, comment: "Roadmap item detail: a11y.motion")),
        .init(id: "lang.english", status: .shipped("1.0.3"),
              title: NSLocalizedString("영어 지원", bundle: bundle, comment: "Roadmap item: lang.english"),
              detail: NSLocalizedString("앱을 영어로도 쓸 수 있어요.", bundle: bundle, comment: "Roadmap item detail: lang.english")),
        .init(id: "lang.more", status: .shipped("1.0.3"),
              title: NSLocalizedString("더 많은 언어", bundle: bundle, comment: "Roadmap item: lang.more"),
              detail: NSLocalizedString("더 많은 나라 말로 앱을 쓸 수 있게 해요.", bundle: bundle, comment: "Roadmap item detail: lang.more")),
        .init(id: "whatsnew", status: .shipped("1.0.3"),
              title: NSLocalizedString("업데이트 소식", bundle: bundle, comment: "Roadmap item: whatsnew"),
              detail: NSLocalizedString("업데이트 뒤 처음 열 때 무엇이 새로 생겼는지 알려 줘요.", bundle: bundle, comment: "Roadmap item detail: whatsnew")),
        .init(id: "haptics", status: .shipped("1.0.3"),
              title: NSLocalizedString("손끝으로 느끼는 반응", bundle: bundle, comment: "Roadmap item: haptics"),
              detail: NSLocalizedString("퀴즈를 맞히거나 틀렸을 때 가볍게 떨려서 알려 줘요.", bundle: bundle, comment: "Roadmap item detail: haptics")),
        .init(id: "siri-ai", status: .planned,
              title: NSLocalizedString("앱 이름 없이 Siri에게 말하기", bundle: bundle, comment: "Roadmap item: siri-ai"),
              detail: NSLocalizedString("앱 이름을 말하지 않아도 Siri가 내 노트를 찾고 하던 레슨을 바로 열어 줘요.", bundle: bundle, comment: "Roadmap item detail: siri-ai")),
        .init(id: "widgets", status: .shipped("2026.50.1"),
              title: NSLocalizedString("홈 화면 위젯", bundle: bundle, comment: "Roadmap item: widgets"),
              detail: NSLocalizedString("앱을 열지 않고 홈 화면에서 오늘 할 공부를 확인해요.", bundle: bundle, comment: "Roadmap item detail: widgets")),
        .init(id: "sync.icloud", status: .planned,
              title: NSLocalizedString("기기 간 동기화", bundle: bundle, comment: "Roadmap item: sync.icloud"),
              detail: NSLocalizedString("기기를 바꿔도 학습 기록과 노트가 그대로 이어져요.", bundle: bundle, comment: "Roadmap item detail: sync.icloud")),
        .init(id: "backup", status: .shipped("1.0.7"),
              title: NSLocalizedString("백업과 내보내기", bundle: bundle, comment: "Roadmap item: backup"),
              detail: NSLocalizedString("학습 기록과 노트를 파일로 저장하고 다시 불러올 수 있어요.", bundle: bundle, comment: "Roadmap item detail: backup")),
        .init(id: "notifications", status: .building,
              title: NSLocalizedString("공부 알림", bundle: bundle, comment: "Roadmap item: notifications"),
              detail: NSLocalizedString("잊지 않도록 정해 둔 때에 알림으로 알려 줘요.", bundle: bundle, comment: "Roadmap item detail: notifications")),
        .init(id: "fold", status: .planned,
              title: NSLocalizedString("펼치는 아이폰 화면", bundle: bundle, comment: "Roadmap item: fold"),
              detail: NSLocalizedString("펼치는 아이폰에서 넓은 화면을 두 쪽으로 나눠 써요.", bundle: bundle, comment: "Roadmap item detail: fold")),
        .init(id: "data.delete", status: .planned,
              title: NSLocalizedString("내 데이터 한 번에 지우기", bundle: bundle, comment: "Roadmap item: data.delete"),
              detail: NSLocalizedString("원하면 앱 안에서 학습 기록과 노트를 모두 지울 수 있어요.", bundle: bundle, comment: "Roadmap item detail: data.delete")),
        .init(id: "autosave", status: .planned,
              title: NSLocalizedString("하던 일 이어서 하기", bundle: bundle, comment: "Roadmap item: autosave"),
              detail: NSLocalizedString("적다가 앱이 꺼져도 쓰던 답이 남아 있어요.", bundle: bundle, comment: "Roadmap item detail: autosave")),
    ]}
}

// MARK: - 화면

/// 설정 ▸ 앞으로 만들 기능. "이런 기능이 있으면 좋겠어요" 는 LeeoKit 피드백 창을 연다.
struct RoadmapScreen: View {
    @State private var showFeedback = false

    var body: some View {
        LeeoRoadmapView<HigGymSpec>(onSuggest: { showFeedback = true })
            .sheet(isPresented: $showFeedback) { Group {
                NavigationStack {
                    LeeoFeedbackView<HigGymSpec>()
                }
            }.arabicLayout() }
    }
}
