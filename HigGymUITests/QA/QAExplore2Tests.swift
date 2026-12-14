import XCTest

/// 화면 계층과 그림만 남기는 둘째 탐색(단언 없음). QA_EXPLORE 가 있을 때만 돈다.
@MainActor
final class QAExplore2Tests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    override func invokeTest() {
        guard ProcessInfo.processInfo.environment["QA_EXPLORE"] != nil else { return }
        super.invokeTest()
    }

    private func start() -> XCUIApplication { let app = QA.launch(scripted: false); QA.enter(app); return app }
    private func tapIfThere(_ element: XCUIElement, _ timeout: TimeInterval = 4) { if element.waitForExistence(timeout: timeout), element.isHittable { element.tap() } }

    func testWalkExtra() {
        // 샘플 앱: 시트를 닫은 본 화면, 편집, 검색
        var app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "퀴즈"))
        tapIfThere(QA.button(app, startsWith: "샘플 앱 뜯어보기")); sleep(2)
        QA.close(app); sleep(1)
        QA.record(app, "x1-sample-main", in: self)
        tapIfThere(app.buttons["편집"], 2); sleep(1)
        QA.record(app, "x1-sample-edit", in: self)
        app.terminate()

        // 실수 목록과 고르개, 5번 상세
        app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "실수")); sleep(2)
        QA.record(app, "x2-mistakes", in: self)
        tapIfThere(QA.button(app, startsWith: "5, ")); sleep(2)
        QA.record(app, "x2-mistake-5", in: self)
        app.swipeUp(); sleep(1)
        QA.record(app, "x2-mistake-5b", in: self)
        app.terminate()

        // 피드백 양식 아래쪽
        app = start()
        tapIfThere(app.buttons["설정"])
        let row = QA.button(app, startsWith: "피드백 보내기")
        _ = row.waitForExistence(timeout: 4)
        QA.scrollTo(row, in: app, max: 5)
        tapIfThere(row); sleep(2)
        QA.record(app, "x3-feedback", in: self)
        app.swipeUp(); sleep(1)
        QA.record(app, "x3-feedback-2", in: self)
        app.terminate()

        // 실습실 아래쪽
        app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "실습실"))
        tapIfThere(QA.button(app, startsWith: "툴바 배치")); sleep(2)
        for i in 0..<4 { app.swipeUp(velocity: .slow); sleep(1); QA.record(app, "x4-lab-\(i)", in: self) }
        app.terminate()

        // 원칙 목록과 둘째 원칙
        app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "원칙")); sleep(2)
        QA.record(app, "x5-principles", in: self)
        app.terminate()

        // Siri와 단축어, 함께 쓰는 앱, 응원하기
        for (index, name) in ["Siri와 단축어", "함께 쓰는 앱", "개발자 응원하기", "새로운 기능"].enumerated() {
            app = start()
            tapIfThere(app.buttons["설정"])
            let target = QA.button(app, startsWith: name)
            _ = target.waitForExistence(timeout: 3)
            QA.scrollTo(target, in: app, max: 5)
            tapIfThere(target); sleep(2)
            QA.record(app, "x6-\(index)", in: self)
            app.terminate()
        }
    }
}
