import XCTest

/// 화면을 돌며 계층과 그림만 남긴다. 단언은 없다. QA 가 화면 찾는 법을 배우는 용도라 평소에는 건너뛴다
/// (TEST_RUNNER_QA_EXPLORE=1 일 때만 돈다).
@MainActor
final class QAExploreTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    override func invokeTest() {
        guard ProcessInfo.processInfo.environment["QA_EXPLORE"] != nil else { return }
        super.invokeTest()
    }

    private func tapIfThere(_ element: XCUIElement, _ timeout: TimeInterval = 4) {
        if element.waitForExistence(timeout: timeout) { element.tap() }
    }

    func testWalkDeeper() {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        QA.tab(app, 1); sleep(1)
        QA.record(app, "c1-notes", in: self)
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "퀴즈"))
        tapIfThere(QA.button(app, startsWith: "샘플 앱 뜯어보기")); sleep(2)
        QA.record(app, "c2-quiz-sample", in: self)
        app.terminate()

        let b = QA.launch(scripted: false)
        QA.enter(b)
        QA.tab(b, 2)
        tapIfThere(QA.button(b, startsWith: "퀴즈"))
        b.swipeUp()
        tapIfThere(QA.button(b, startsWith: "1, Toolbar")); sleep(2)
        QA.record(b, "c3-quiz-chapter", in: self)
        b.terminate()

        let c = QA.launch(scripted: false)
        QA.enter(c)
        QA.tab(c, 2)
        tapIfThere(QA.button(c, startsWith: "실습실"))
        tapIfThere(QA.button(c, startsWith: "툴바 배치")); sleep(2)
        QA.record(c, "c4-lab-toolbar", in: self)
        c.terminate()

        let d = QA.launch(scripted: false)
        QA.enter(d)
        QA.tab(d, 2)
        tapIfThere(QA.button(d, startsWith: "항목"))
        tapIfThere(d.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1.1.1")).firstMatch); sleep(2)
        QA.record(d, "c5-item", in: self)
        d.terminate()

        let e = QA.launch(scripted: false)
        QA.enter(e)
        QA.tab(e, 2)
        tapIfThere(QA.button(e, startsWith: "실수"))
        tapIfThere(QA.button(e, startsWith: "1, ")); sleep(2)
        QA.record(e, "c6-mistake", in: self)
        e.terminate()

        let f = QA.launch(scripted: false)
        QA.enter(f)
        QA.tab(f, 2)
        tapIfThere(QA.button(f, startsWith: "원칙"))
        tapIfThere(f.buttons.matching(NSPredicate(format: "label CONTAINS %@", "8.1.1")).firstMatch); sleep(2)
        QA.record(f, "c7-principle", in: self)
        f.terminate()

        for (index, row) in ["피드백 보내기", "Siri와 단축어", "백업 및 복원", "앞으로 만들 기능", "함께 쓰는 앱", "개발자 응원하기"].enumerated() {
            let s = QA.launch(scripted: false)
            QA.enter(s)
            tapIfThere(s.buttons["설정"])
            let target = QA.button(s, startsWith: row)
            _ = target.waitForExistence(timeout: 3)
            QA.scrollTo(target, in: s, max: 4)
            if target.exists { target.tap() }
            sleep(2)
            QA.record(s, "c8-\(index)-settings", in: self, tree: index == 2)
            s.terminate()
        }
    }
}
