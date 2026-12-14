import XCTest

/// 지난 QA 가 열어 보지 않은 무료 범위의 나머지: 레슨 3 끝까지, 무료 실수 2~10 상세, 원칙 일곱 개 모두.
/// 한국어 고정, 무료 상태, 실제 사용자처럼 켠다. 시험마다 제 글자표를 쓴다.
@MainActor
final class QANextTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start() -> XCUIApplication {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        return app
    }

    private func stepValue(_ app: XCUIApplication) -> String {
        (app.otherElements["진행 단계"].value as? String) ?? ""
    }

    /// 줄이 아래에 떠 있는 검색칸 · 탭 막대에 가리지 않게 화면 위쪽으로 끌어올린 뒤 누른다.
    private func tapClear(_ row: XCUIElement, in app: XCUIApplication) {
        let height = app.windows.firstMatch.frame.height
        var tries = 0
        while row.exists, row.frame.midY > height * 0.68, tries < 3 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)))
            sleep(1); tries += 1
        }
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.25)).tap()
    }

    private func staticLabels(_ app: XCUIApplication) -> Set<String> {
        let regex = try! NSRegularExpression(pattern: "label: '([^']*)'")
        var found: Set<String> = []
        for line in app.debugDescription.split(separator: "\n") where line.contains("StaticText") {
            let text = String(line)
            if let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let range = Range(match.range(at: 1), in: text) {
                found.insert(String(text[range]))
            }
        }
        return found
    }

    // MARK: 무료 레슨의 마지막(3편)도 끝까지 되고, 쓴 글과 마침 표시가 다시 켠 뒤에도 남는다

    func testLesson3ToTheEndKeepsNoteAndDoneMarkAfterRelaunch() {
        let mark = "QAthree\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        var app = start()
        let row = QA.button(app, startsWith: "3, ")
        XCTAssertTrue(row.waitForExistence(timeout: 8), "레슨 3 줄이 없다")
        QA.scrollTo(row, in: app, max: 4)
        row.tap()
        let next = app.buttons["lesson.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "레슨 3 이 열리지 않는다")

        // 어느 단계에서 이어지든 끝까지 간다. 글 쓰는 칸이 나오면 글자표를 적는다.
        var typed = 0, rounds = 0
        while next.exists, rounds < 12 {
            rounds += 1
            let editor = app.textViews.firstMatch
            if editor.waitForExistence(timeout: 1.5), editor.isHittable, !((editor.value as? String) ?? "").contains(mark) {
                editor.tap(); editor.typeText("\(mark)n\(typed) "); typed += 1
            }
            let before = stepValue(app)
            if before.contains("중 5단계") {
                next.tap(); sleep(2)
                break
            }
            next.tap()
            let deadline = Date().addingTimeInterval(2.5)
            while Date() < deadline, stepValue(app) == before { usleep(200_000) }
        }
        QA.record(app, "next-lesson3-finished", in: self)
        XCTAssertGreaterThan(typed, 0, "레슨 3 에 글을 쓸 칸이 한 번도 나오지 않았다")
        if QA.paywallShown(app, timeout: 3) { QA.close(app) }
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 1).waitForExistence(timeout: 8), "레슨 3 을 마쳐도 목록으로 돌아오지 않는다")
        sleep(1)
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: mark).waitForExistence(timeout: 6), "레슨 3 에서 쓴 글이 노트 탭에 없다")

        app.terminate()
        app = start()
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: mark).waitForExistence(timeout: 6), "다시 켜니 레슨 3 의 노트가 사라졌다")
        QA.tab(app, 0)
        let again = QA.button(app, startsWith: "3, ")
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        XCTAssertTrue(again.label.contains("마침"), "다시 켜니 레슨 3 이 마침으로 남아 있지 않다: \(again.label)")
    }

    // MARK: 무료 실수 2~10 이 모두 열리고, 세 가지(무엇을 · 그때는 왜 · 고치면)가 있고, 목록으로 돌아온다

    func testFreeMistakes2To10OpenWithRetroPartsAndReturn() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실수").tap()
        XCTAssertTrue(QA.button(app, startsWith: "전체").waitForExistence(timeout: 5), "실수 목록이 열리지 않는다")
        var broken: [String] = []
        for number in 2...10 {
            let row = QA.button(app, startsWith: "\(number), ")
            QA.scrollTo(row, in: app, max: 8)
            guard row.exists, row.isHittable else { broken.append("\(number): 줄에 닿을 수 없다"); continue }
            tapClear(row, in: app)
            if !QA.text(app, containing: "고치면").waitForExistence(timeout: 5) { broken.append("\(number): '고치면' 이 없다") }
            if !QA.text(app, containing: "그때는 왜").exists { broken.append("\(number): '그때는 왜' 가 없다") }
            if QA.paywallShown(app, timeout: 1) { broken.append("\(number): 무료라던 실수에 요금 안내가 뜬다"); QA.close(app); continue }
            if number == 7 { QA.record(app, "next-mistake-7", in: self) }
            QA.back(app); sleep(1)
            if !QA.button(app, startsWith: "전체").waitForExistence(timeout: 4) { broken.append("\(number): 목록으로 돌아오지 않는다"); break }
        }
        XCTAssertTrue(broken.isEmpty, "무료 실수 상세: \(broken)")
    }

    // MARK: 원칙 일곱 개가 모두 열리고 돌아온다

    func testAllSevenPrinciplesOpenAndReturn() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "원칙").tap()
        let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "8.1.1")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 6), "원칙 목록이 열리지 않는다")
        var broken: [String] = []
        for number in 1...7 {
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "8.1.\(number)")).firstMatch
            QA.scrollTo(row, in: app, max: 8)
            guard row.exists, row.isHittable else { broken.append("8.1.\(number): 줄에 닿을 수 없다"); continue }
            let list = staticLabels(app)
            tapClear(row, in: app); sleep(2)
            if app.state != .runningForeground { broken.append("8.1.\(number): 앱이 죽었다"); break }
            if staticLabels(app) == list { broken.append("8.1.\(number): 눌러도 화면이 그대로다") }
            if number == 4 { QA.record(app, "next-principle-4", in: self) }
            QA.back(app); sleep(1)
            if !first.waitForExistence(timeout: 4) && !row.exists { broken.append("8.1.\(number): 목록으로 돌아오지 않는다"); break }
        }
        XCTAssertTrue(broken.isEmpty, "원칙 상세: \(broken)")
    }
}

/// 그림과 화면 계층만 남기는 셋째 탐색(단언 없음). QA_EXPLORE 가 있을 때만 돈다.
/// 지난 실행이 "다시 살피지 않았다" 고 적은 것: 노트를 지우는 길, 샘플 앱 새 노트의 시각 · 검색, 실습실 코드 복사 · 비우기,
/// 한국어 백업 알림의 단추, 그리고 가장 큰 글자 크기의 주요 화면.
@MainActor
final class QAExplore3Tests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    override func invokeTest() {
        guard ProcessInfo.processInfo.environment["QA_EXPLORE"] != nil else { return }
        super.invokeTest()
    }

    private func start() -> XCUIApplication { let app = QA.launch(scripted: false); QA.enter(app); return app }
    private func tapIfThere(_ element: XCUIElement, _ timeout: TimeInterval = 4) { if element.waitForExistence(timeout: timeout), element.isHittable { element.tap() } }

    func testWalkNotesAndSample() {
        // 노트 탭: 줄을 밀거나 길게 눌러 지울 수 있는가
        var app = start()
        QA.tab(app, 1); sleep(2)
        QA.record(app, "y1-notes", in: self)
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.45))
        mid.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.45))); sleep(1)
        QA.record(app, "y1-notes-swiped", in: self)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).press(forDuration: 1.3); sleep(1)
        QA.record(app, "y1-notes-longpress", in: self)
        app.terminate()

        // 샘플 앱: 새 노트의 시각, 검색
        app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "퀴즈"))
        tapIfThere(QA.button(app, startsWith: "샘플 앱 뜯어보기")); sleep(2)
        QA.close(app); sleep(1)
        tapIfThere(app.buttons["새 노트"]); sleep(1)
        let field = app.textFields.allElementsBoundByIndex.last { $0.isHittable } ?? app.textViews.allElementsBoundByIndex.last { $0.isHittable }
        field?.tap(); field?.typeText("QAnewnote")
        let done = app.buttons.matching(NSPredicate(format: "label IN %@", ["완료", "저장"])).allElementsBoundByIndex.last { $0.isHittable }
        done?.tap(); sleep(1)
        QA.record(app, "y2-sample-new-note-time", in: self)
        let search = app.searchFields.firstMatch
        if search.exists, search.isHittable {
            search.tap(); search.typeText("장보기"); sleep(1)
            QA.record(app, "y2-sample-search", in: self)
        } else {
            let attachment = XCTAttachment(string: "샘플 앱에 눌리는 검색칸이 없다 (exists=\(search.exists))")
            attachment.name = "y2-sample-search-missing.txt"; attachment.lifetime = .keepAlways
            add(attachment)
        }
        app.terminate()
    }

    func testWalkLabAndBackup() {
        // 실습실: 코드 복사, 비우기
        var app = start()
        QA.tab(app, 2)
        tapIfThere(QA.button(app, startsWith: "실습실"))
        tapIfThere(QA.button(app, startsWith: "툴바 배치")); sleep(2)
        QA.record(app, "y3-lab-top", in: self)
        tapIfThere(QA.button(app, startsWith: "비우기"), 2); sleep(1)
        QA.record(app, "y3-lab-after-clear", in: self)
        let code = QA.button(app, startsWith: "생성된 SwiftUI 코드")
        QA.scrollTo(code, in: app, max: 8)
        tapIfThere(code, 2); sleep(1)
        app.swipeUp(); sleep(1)
        QA.record(app, "y3-lab-code", in: self)
        let copy = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "복사")).allElementsBoundByIndex.last { $0.isHittable }
        copy?.tap(); sleep(1)
        QA.record(app, "y3-lab-code-copied", in: self)
        app.terminate()

        // 백업: 지금 백업을 누른 바로 뒤의 알림
        app = start()
        tapIfThere(app.buttons["설정"])
        let row = QA.button(app, startsWith: "백업 및 복원")
        _ = row.waitForExistence(timeout: 4)
        QA.scrollTo(row, in: app, max: 5)
        tapIfThere(row)
        tapIfThere(app.buttons["지금 백업"])
        _ = app.alerts.firstMatch.waitForExistence(timeout: 4)
        QA.record(app, "y4-backup-alert", in: self)
        tapIfThere(app.alerts.buttons.firstMatch, 1)
        app.terminate()
    }

    /// 가장 큰 글자 크기(AX5)로 주요 화면을 그림으로 남긴다.
    func testWalkLargestText() {
        for language in ["ko", "en-US"] {
            let app = XCUIApplication(bundleIdentifier: QA.bundleID)
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", QA.locales[language] ?? "en_US",
                                   "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            app.launch()
            QA.enter(app)
            _ = app.tabBars.firstMatch.waitForExistence(timeout: 15)
            QA.record(app, "z-\(language)-1-course", in: self, tree: false)
            let locked = QA.button(app, startsWith: "4, ")
            QA.scrollTo(locked, in: app, max: 6)
            tapIfThere(locked, 2); sleep(2)
            QA.record(app, "z-\(language)-2-paywall", in: self, tree: false)
            app.swipeUp(); sleep(1)
            QA.record(app, "z-\(language)-2-paywall-b", in: self, tree: false)
            QA.close(app); sleep(1)
            QA.tab(app, 1); sleep(1)
            QA.record(app, "z-\(language)-3-notes", in: self, tree: false)
            QA.tab(app, 2); sleep(1)
            QA.record(app, "z-\(language)-4-library", in: self, tree: false)
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "퀴즈", "Quiz")).firstMatch.tap(); sleep(2)
            QA.record(app, "z-\(language)-5-quiz", in: self, tree: false)
            app.terminate()
        }
    }
}
