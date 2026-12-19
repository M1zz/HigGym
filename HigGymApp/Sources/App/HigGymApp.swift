import SwiftUI
import TipKit
import LeeoKit
import UserNotifications

@main
struct HigGymApp: App {
    /// 둘 다 금고(bootstrap 안)가 예약된 복원을 먼저 적용한 뒤에 읽도록 init 에서 만든다.
    @State private var progress: ProgressStore
    @State private var notebook: NotebookStore
    @Environment(\.scenePhase) private var scenePhase

    /// 켤 때마다 같은 자리에서 죽는 일을 알아채는 가드. 두 번 연속 첫 화면까지 못 가면 다음 실행을 세이프 모드로 연다.
    private static let crashGuard = LeeoCrashLoopGuard(name: "app", defaults: .standard)

    init() {
        // LeeoKit 계약을 켜는 한 줄 (→ HigGymSpec.swift). 실행 횟수 기록 · 익명 사용 통계 ·
        // 크래시 진단 · 원격 킬스위치(→ HigGymFlags.swift) · DEBUG 프리플라이트.
        // 통계·진단·플래그는 FeedbackHub(CloudKit)를 쓴다, 그 iCloud 컨테이너 권한은 HigGymApp/HigGym.entitlements 에 있다.
        LeeoKit.bootstrap(HigGymSpec.self, flags: HigGymFlag.self)
        #if DEBUG
        // 감사는 25개 언어의 번역표를 다 읽는다(맥 Debug 에서 0.2초): 첫 화면을 붙잡지 않게 메인 밖에서.
        Task.detached(priority: .utility) { Self.logContractAudit() }
        #endif

        _progress = State(initialValue: ProgressStore())
        let notebook = NotebookStore.shared
        // 세이프 모드: 연속으로 죽었다면 가장 의심스러운 두 가지를 건너뛴다.
        // ① 하다 만 레슨을 멈춘 단계(실물 크기 비교 화면 등)에서 다시 여는 일 → 그 레슨의 첫 단계부터 연다. 쓴 글은 그대로다.
        // ② 기능 안내 말풍선(TipKit) 저장소 → 이번 실행에서는 켜지 않는다.
        let isSafeMode = Self.crashGuard.beginLaunch()
        if isSafeMode {
            HigGymLog.launch.error("연속으로 시작에 실패해 세이프 모드로 엽니다")
            notebook.rewindResumeToFirstStep()
        }
        _notebook = State(initialValue: notebook)

        // 기능 안내 말풍선(→ FeatureTips.swift). 스크린샷 검증 실행에서는 화면을 가리지 않게 켜지 않는다.
        if !isSafeMode, LeeoRemoteFlags.isEnabled(HigGymFlag.featureTipsEnabled), !DebugLaunch.isScripted {
            try? Tips.configure()
        }
        HigGymFunnel.reach(.firstOpen)
        // 정한 요일의 레슨 알림을 누르면 그 레슨을 연다 (→ ComebackReminder.swift).
        UNUserNotificationCenter.current().delegate = ComebackReminderDelegate.shared
    }

    #if DEBUG
    /// 부트스트랩의 감사는 Xcode 콘솔에만 찍힌다. 기기에서 Xcode 없이 띄운 개발 빌드(시연 · 촬영)에서도
    /// 계약 문제가 보이도록 같은 감사 결과를 통합 로그(launch)에 남긴다. 출시를 막는 것은 단위 시험이다.
    nonisolated private static func logContractAudit() {
        let issues = LeeoPreflight.audit(HigGymSpec.self)
        guard !issues.isEmpty else {
            HigGymLog.launch.info("LeeoPreflight: 계약 문제 없음")
            return
        }
        for issue in issues {
            let line = "LeeoPreflight \(issue.severity.symbol) [\(issue.code)] \(issue.message)"
            if issue.severity == .error {
                HigGymLog.launch.error("\(line, privacy: .public)")
            } else {
                HigGymLog.launch.warning("\(line, privacy: .public)")
            }
        }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView()
                .arabicLayout()
                #if DEBUG && targetEnvironment(macCatalyst)
                .onAppear { MacShotWindow.applyIfAsked() }
                #endif
                .environment(progress)
                .environment(notebook)
                // 다크를 강제하지 않는다 - 팔레트가 두 모드를 다 갖고 있고,
                // 예제는 시스템 컴포넌트라 모드를 따라가야 실물과 같아진다.
                .tint(.hgAccent)
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(HigGymSpec.self)
                // App Store 이벤트 링크(<번들 ID>://paywall)로 열리면 요금제를 띄운다 (LeeoKit).
                .leeoPaywallLink { HigGymPaywallView().environment(progress).environment(notebook) }
                // 홈 화면 위젯을 누르면 다음 레슨을 연다
                .onOpenURL { url in
                    if url == LessonSnapshot.url { IntentInbox.shared.pending = .resumeLesson }
                }
                // 첫 화면이 뜨고 몇 초 살아 있으면 이번 시작은 성공이다.
                .task { Self.crashGuard.markLaunchSucceededAfterSurvivalDelay() }
                // 콘텐츠를 메인 밖에서 미리 읽어, 처음 여는 화면이 해독하느라 멈추지 않게 한다.
                .task { await ContentLocalization.preload() }
        }
        // 노트 Spotlight 색인을 지금 글에 맞춘다
        .onChange(of: scenePhase) { _, phase in
            if phase == .active || phase == .background {
                Task { await NoteQuery.reindex() }
                notebook.snapshot.save()
            }
            // 레슨 알림의 본문을 지금 다음 레슨으로 다시 쓴다.
            if phase == .background { ComebackReminder.refresh() }
        }
    }
}
