import XCTest

/// 스토어가 약속한 일 가운데 "화면이 열린다" 를 넘어 결과까지 따라가는 시험. 한국어 고정, 무료 상태.
/// (실습실의 실시간 판정, 항목 그림 누르기, 예제 · 샘플 앱에서 돌아오기, 다시 하기로 고친 글의 저장, 설정 값 저장)
@MainActor
final class QADeepTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start() -> XCUIApplication {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        return app
    }

    private func marker(_ tag: String) -> String { "QA\(tag)\(Int(Date().timeIntervalSince1970) % 1_000_000)" }

    /// 화면 계층에서 두 표지 사이에 있는 글(label)만 차례로 모은다.
    private func labels(_ app: XCUIApplication, from start: String, to end: String) -> [String] {
        var inside = false
        var found: [String] = []
        let regex = try! NSRegularExpression(pattern: "label: '([^']*)'")
        for line in app.debugDescription.split(separator: "\n") {
            let text = String(line)
            guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let range = Range(match.range(at: 1), in: text) else { continue }
            let label = String(text[range])
            if label == end { inside = false }
            if inside, text.contains("StaticText") { found.append(label) }
            if label == start { inside = true }
        }
        return found
    }

    // MARK: 실습실: 설정을 바꾸면 판정이 바뀐다

    func testToolbarLabVerdictFollowsSettings() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실습실").tap()
        QA.button(app, startsWith: "툴바 배치").tap()
        let run = app.buttons["전체 화면으로 실행"]
        XCTAssertTrue(run.waitForExistence(timeout: 6), "툴바 실습실이 열리지 않는다")

        func verdict() -> [String] { labels(app, from: "실시간 판정", to: "생성된 SwiftUI 코드") }

        QA.button(app, startsWith: "액션 하나").tap(); sleep(1)
        let single = verdict()
        XCTAssertFalse(single.isEmpty, "실시간 판정 칸이 비어 있다")
        XCTAssertTrue(single.contains { $0.hasPrefix("기준 통과") }, "액션 하나인 구성인데 통과 판정이 없다: \(single)")

        QA.button(app, startsWith: "전부 채우기").tap(); sleep(1)
        let full = verdict()
        XCTAssertNotEqual(full, single, "구성을 바꿨는데 판정이 그대로다")
        XCTAssertTrue(full.contains { $0.contains("1.1.9") }, "네 자리를 다 채웠는데 1.1.9 를 짚지 않는다: \(full)")
        let attachment = XCTAttachment(string: "액션 하나:\n\(single.joined(separator: "\n"))\n\n전부 채우기:\n\(full.joined(separator: "\n"))")
        attachment.name = "deep-lab-verdicts.txt"; attachment.lifetime = .keepAlways
        add(attachment)

        QA.button(app, startsWith: "완료를 하단에").tap(); sleep(1)
        let bottom = verdict()
        XCTAssertNotEqual(bottom, full, "구성을 바꿨는데 판정이 그대로다")
        XCTAssertTrue(bottom.contains { $0.contains("8.1.2") }, "완료를 하단에 뒀는데 8.1.2 를 짚지 않는다: \(bottom)")
        app.swipeUp(); app.swipeUp()
        QA.record(app, "deep-lab-verdict-bottom", in: self, tree: false)
        app.swipeDown(); app.swipeDown(); app.swipeDown()

        // 실제 화면으로 띄우고 돌아온다
        XCTAssertTrue(run.isHittable, "전체 화면으로 실행이 눌리지 않는 자리에 있다")
        run.tap(); sleep(2)
        QA.record(app, "deep-lab-fullscreen", in: self)
        let back = app.buttons.matching(identifier: "돌아가기").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(back, "전체 화면에서 돌아갈 단추가 없다")
        back?.tap(); sleep(1)
        XCTAssertTrue(run.waitForExistence(timeout: 4) && run.isHittable, "전체 화면에서 실습실로 돌아오지 않는다")
    }

    // MARK: 항목: 그림의 부위를 누르면 근거가 나온다 · 예제에서 돌아온다

    func testTopicMockupPartShowsReasonAndExampleReturns() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "항목").tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1.1.1")).firstMatch.tap()
        let example = QA.button(app, startsWith: "예제 보기")
        XCTAssertTrue(example.waitForExistence(timeout: 5), "항목 상세에 예제 화면이 없다")
        XCTAssertTrue(app.staticTexts["그림의 부위를 눌러보세요"].exists, "그림을 눌러 보라는 안내가 없다")

        func caption() -> [String] { labels(app, from: "그림이 아니라 실제로 동작하는 화면, 눌러보고 스크롤해 보세요", to: "어느 상황에서") }
        let before = caption()
        var after = before
        let top = example.frame.maxY
        search: for dy in [40.0, 70, 100, 140, 200, 300] {
            for x in [0.86, 0.5, 0.14] {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
                    .withOffset(CGVector(dx: app.frame.width * x, dy: top + dy)).tap()
                usleep(500_000)
                after = caption()
                if after != before { break search }
            }
        }
        QA.record(app, "deep-topic-part-tapped", in: self)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertNotEqual(after, before, "그림의 부위를 여기저기 눌러도 그 자리의 설명이 나오지 않는다")

        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["닫기", "확인"])).allElementsBoundByIndex.last { $0.isHittable }
        close?.tap()
        QA.scrollTo(example, in: app, max: 1)
        example.tap()
        sleep(2)
        QA.close(app); sleep(1)                              // 예제 안내 시트
        let back = app.buttons.matching(identifier: "돌아가기").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(back, "예제 화면에 돌아갈 단추가 없다")
        QA.record(app, "deep-topic-example", in: self, tree: false)
        back?.tap(); sleep(1)
        XCTAssertTrue(example.waitForExistence(timeout: 4) && example.isHittable, "예제에서 항목으로 돌아오지 않는다")
        XCTAssertFalse(app.buttons["돌아가기"].exists, "돌아가기를 눌러도 예제 화면이 남아 있다")
    }

    // MARK: 원칙: 어긴 구성과 지킨 구성을 뒤집어 본다

    func testPrincipleExampleFlipsBrokenAndKept() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "원칙").tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "8.1.1")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["기준을 통과한 예"].waitForExistence(timeout: 5), "원칙 상세에 통과한 예가 없다")
        XCTAssertTrue(app.staticTexts["기준을 위반한 예"].exists, "원칙 상세에 위반한 예가 없다")
        let example = QA.button(app, startsWith: "예제 보기")
        XCTAssertTrue(example.exists, "원칙 상세에 예제 화면이 없다")
        example.tap(); sleep(2)
        QA.record(app, "deep-principle-example", in: self)
        // 예제 안내 시트를 닫고, 맨 위 스위치로 어긴 구성 ↔ 지킨 구성을 뒤집는다
        QA.close(app); sleep(1)
        let toggle = app.switches.allElementsBoundByIndex.last
        XCTAssertNotNil(toggle, "어긴 구성과 지킨 구성을 바꾸는 스위치가 없다")
        func visible() -> Set<String> { Set(app.staticTexts.allElementsBoundByIndex.map(\.label)) }
        let first = visible(), value = toggle?.value as? String
        toggle?.tap(); sleep(1)
        QA.record(app, "deep-principle-example-flipped", in: self, tree: false)
        XCTAssertNotEqual(toggle?.value as? String, value, "스위치가 바뀌지 않는다")
        XCTAssertNotEqual(visible(), first, "구성을 뒤집어도 화면의 글이 그대로다")
        let back = app.buttons.matching(identifier: "돌아가기").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(back, "원칙 예제에 돌아갈 단추가 없다")
        back?.tap()
        XCTAssertTrue(example.waitForExistence(timeout: 4) && example.isHittable, "원칙 예제에서 돌아오지 않는다")
    }

    // MARK: 퀴즈의 샘플 앱: 열리고, 이유를 보여 주고, 돌아온다

    func testSampleAppExplainsDecisionAndReturns() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        QA.button(app, startsWith: "샘플 앱 뜯어보기").tap()
        let decision = QA.button(app, startsWith: "목록의 행")
        XCTAssertTrue(decision.waitForExistence(timeout: 6), "샘플 앱의 결정 목록이 뜨지 않는다")
        let before = app.debugDescription.count
        decision.tap(); sleep(1)
        QA.record(app, "deep-sample-decision", in: self)
        XCTAssertNotEqual(app.debugDescription.count, before, "결정을 눌러도 이유가 나오지 않는다")
        QA.close(app); sleep(1)
        let back = app.buttons["돌아가기"]
        XCTAssertTrue(back.waitForExistence(timeout: 4) && back.isHittable, "샘플 앱에서 돌아갈 단추가 없다")
        back.tap()
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 5), "샘플 앱에서 퀴즈로 돌아오지 않는다")
    }

    // MARK: 마친 레슨을 다시 해 글을 고치면, 고친 글이 다시 켠 뒤에도 남는다

    private func finishLesson(_ app: XCUIApplication, learned: String) {
        let next = app.buttons["lesson.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "레슨이 열리지 않았다")
        func step() -> String { (app.otherElements["진행 단계"].value as? String) ?? "" }
        for _ in 0..<4 {
            let before = step()
            var moved = false
            for _ in 0..<2 where !moved {
                next.tap()
                let deadline = Date().addingTimeInterval(2.5)
                while Date() < deadline, !moved { moved = step() != before; usleep(200_000) }
            }
            XCTAssertTrue(moved, "다음을 두 번 눌러도 단계가 \(before) 에서 넘어가지 않는다")
        }
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "배운 것 입력칸이 없다")
        editor.tap(); editor.typeText(learned)
        next.tap()
        if QA.paywallShown(app, timeout: 3) { QA.close(app) }
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 1).waitForExistence(timeout: 8), "레슨을 마쳐도 목록으로 돌아오지 않는다")
        sleep(1)
    }

    func testRedoLessonKeepsEditedNoteAfterRelaunch() {
        let first = marker("one"), second = marker("two")
        var app = start()
        QA.button(app, startsWith: "1, ").tap()
        finishLesson(app, learned: first)
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: first).waitForExistence(timeout: 6), "배운 것이 노트 탭에 쌓이지 않았다")

        QA.tab(app, 0)
        QA.button(app, startsWith: "1, ").tap()
        finishLesson(app, learned: second)
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: second).waitForExistence(timeout: 6), "다시 하며 고친 글이 노트에 없다")
        QA.record(app, "deep-notes-after-redo", in: self)

        app.terminate()
        app = start()
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: second).waitForExistence(timeout: 6), "다시 켜니 고친 글이 사라졌다")

        // 노트를 지우는 길이 있는지 둘러본다(단언 없음: 보고서용 그림)
        let card = QA.button(app, startsWith: "1, ")
        if card.exists {
            card.swipeLeft(); sleep(1)
            QA.record(app, "deep-notes-swipe-left", in: self)
            card.press(forDuration: 1.2); sleep(1)
            QA.record(app, "deep-notes-long-press", in: self)
        }
    }

    // MARK: 설정 값이 남는다 · 백업 화면의 단추

    private func openBackup(_ app: XCUIApplication) {
        app.buttons["설정"].tap()
        let row = QA.button(app, startsWith: "백업 및 복원")
        _ = row.waitForExistence(timeout: 4)
        QA.scrollTo(row, in: app, max: 5)
        row.tap()
        XCTAssertTrue(app.buttons["지금 백업"].waitForExistence(timeout: 5), "백업 화면이 뜨지 않는다")
    }

    private func cloudSwitch(_ app: XCUIApplication) -> XCUIElement {
        app.switches.allElementsBoundByIndex.last!
    }

    func testBackupSwitchPersistsAndBackupNowAddsEntry() {
        var app = start()
        openBackup(app)
        let initial = cloudSwitch(app).value as? String
        let note = XCTAttachment(string: "iCloud 자동 백업 스위치의 처음 값: \(initial ?? "nil")")
        note.name = "deep-backup-initial.txt"; note.lifetime = .keepAlways
        add(note)

        func entries() -> [String] {
            app.buttons.allElementsBoundByIndex.map(\.label).filter { $0.contains("2026.") && $0.contains("(") }
        }
        let before = entries()
        app.buttons["지금 백업"].tap(); sleep(3)
        QA.record(app, "deep-backup-after-now", in: self)
        XCTAssertNotEqual(entries(), before, "지금 백업을 눌러도 백업 목록이 그대로다")

        cloudSwitch(app).tap(); sleep(1)
        let flipped = cloudSwitch(app).value as? String
        XCTAssertNotEqual(flipped, initial, "iCloud 자동 백업 스위치가 바뀌지 않는다")
        app.terminate()

        app = start()
        openBackup(app)
        XCTAssertEqual(cloudSwitch(app).value as? String, flipped, "다시 켜니 iCloud 자동 백업 설정이 처음 값으로 돌아갔다")
        // QA 글이 iCloud 로 올라가지 않게 꺼 둔 채로 끝낸다.
        if (cloudSwitch(app).value as? String) == "1" { cloudSwitch(app).tap() }
    }

    func testBackupExportAndFeedbackFormOpen() {
        var app = start()
        openBackup(app)
        app.buttons["파일로 내보내기"].tap(); sleep(3)
        QA.record(app, "deep-backup-export", in: self)
        XCTAssertEqual(app.state, .runningForeground, "파일로 내보내기를 누르니 앱이 죽었다")
        app.terminate()

        app = start()
        app.buttons["설정"].tap()
        let row = QA.button(app, startsWith: "피드백 보내기")
        _ = row.waitForExistence(timeout: 4)
        QA.scrollTo(row, in: app, max: 5)
        row.tap()
        XCTAssertTrue(QA.text(app, containing: "문의 유형").waitForExistence(timeout: 5), "피드백 양식이 뜨지 않는다")
        QA.record(app, "deep-feedback-form", in: self)
    }
}
