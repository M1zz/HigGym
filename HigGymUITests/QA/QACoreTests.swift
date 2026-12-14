import XCTest

/// 스토어가 약속한 일을 첫 화면부터 따라간다. 한국어 고정, 실제 사용자처럼 HG_ 환경변수 없이 켠다
/// (HG_UITEST 를 주면 잠금이 모두 풀려 무료 범위를 볼 수 없다).
/// 시험마다 제 글자표(marker)를 써서 앞 시험이 남긴 자료에 기대지 않는다.
@MainActor
final class QACoreTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start() -> XCUIApplication {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        return app
    }

    private func marker(_ tag: String) -> String { "QA\(tag)\(Int(Date().timeIntervalSince1970) % 1_000_000)" }

    private func stepValue(_ app: XCUIApplication) -> String {
        (app.otherElements["진행 단계"].value as? String) ?? ""
    }

    /// 다음 단추를 눌러 단계가 바뀔 때까지 기다린다. 말풍선이 첫 누름을 먹으면 한 번 더 누른다.
    private func advance(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let next = app.buttons["lesson.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 8), "다음 단추가 없다", file: file, line: line)
        let before = stepValue(app)
        for _ in 0..<2 {
            next.tap()
            let deadline = Date().addingTimeInterval(2.5)
            while Date() < deadline { if stepValue(app) != before { return }; usleep(200_000) }
        }
        XCTFail("다음을 두 번 눌러도 단계가 \(before) 에서 넘어가지 않는다", file: file, line: line)
    }

    // MARK: 레슨 다섯 단계 → 노트 → 다시 켜도 남음

    func testLessonFiveStepsWritesNoteThatSurvivesRelaunch() {
        let felt = marker("felt"), learned = marker("learned")
        var app = start()
        QA.button(app, startsWith: "2, ").tap()
        XCTAssertTrue(app.buttons["lesson.next"].waitForExistence(timeout: 10), "레슨 2 가 열리지 않았다")
        XCTAssertTrue(stepValue(app).contains("1단계"), "써보기 단계로 시작하지 않는다: \(stepValue(app))")

        advance(app)                                         // 써보기 → 적어보기
        var editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "적어보기 입력칸이 없다")
        editor.tap(); editor.typeText(felt)
        advance(app)                                         // → 이유 확인
        XCTAssertTrue(QA.text(app, containing: felt).waitForExistence(timeout: 4), "이유 확인에서 내가 쓴 글이 나란히 보이지 않는다")
        advance(app)                                         // → 비교
        let broken = app.buttons["이렇게 했다"], fixed = app.buttons["이렇게 고쳤다"]
        XCTAssertTrue(broken.waitForExistence(timeout: 4) && fixed.exists, "어긴 화면 · 고친 화면을 바꾸는 단추가 없다")
        broken.tap(); XCTAssertTrue(broken.isSelected, "어긴 화면으로 바뀌지 않는다")
        fixed.tap(); XCTAssertTrue(fixed.isSelected, "고친 화면으로 바뀌지 않는다")
        advance(app)                                         // → 배운 것
        editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "배운 것 입력칸이 없다")
        editor.tap(); editor.typeText(learned)
        app.buttons["lesson.next"].tap()                     // 마치기
        if QA.paywallShown(app, timeout: 3) { QA.close(app) }
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 1).waitForExistence(timeout: 8))
        sleep(1)
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: learned).waitForExistence(timeout: 6), "배운 것이 노트 탭에 쌓이지 않았다")
        XCTAssertTrue(QA.text(app, containing: felt).exists, "느낀 점이 노트 탭에 보이지 않는다")
        QA.record(app, "core-notes-after-lesson", in: self)

        app.terminate()
        app = start()
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: learned).waitForExistence(timeout: 6), "다시 켜니 노트가 사라졌다")
        QA.tab(app, 0)
        let row = QA.button(app, startsWith: "2, ")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("마침"), "다시 켜니 레슨 2 가 마침으로 남아 있지 않다: \(row.label)")
    }

    // MARK: 무료 범위

    func testFreeLessonsAreThreeAndLockedLessonShowsPaywall() {
        let app = start()
        for number in 1...3 {
            let row = QA.button(app, startsWith: "\(number), ")
            XCTAssertTrue(row.waitForExistence(timeout: 5))
            XCTAssertFalse(row.label.contains("Pro"), "무료라던 레슨 \(number) 이 잠겨 있다")
        }
        let locked = QA.button(app, startsWith: "4, ")
        XCTAssertTrue(locked.label.contains("Pro"), "레슨 4 에 잠금 표시가 없다")
        locked.tap()
        XCTAssertTrue(QA.paywallShown(app), "잠긴 레슨을 눌러도 요금 안내가 뜨지 않는다")
        for plan in ["주간 구독", "월간 구독", "평생 이용권"] {
            let priced = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label MATCHES %@", plan, ".*[0-9].*")).firstMatch
            XCTAssertTrue(priced.exists, "\(plan) 칸이 없거나 값이 비어 있다")
        }
        XCTAssertTrue(app.buttons["구매 복원"].exists, "구매 복원이 없다")
        XCTAssertFalse(app.buttons["lesson.next"].exists, "잠긴 레슨이 열렸다")
        QA.close(app)
        XCTAssertTrue(app.buttons["설정"].waitForExistence(timeout: 5) && app.buttons["설정"].isHittable, "요금 안내를 닫아도 목록으로 돌아오지 않는다")
    }

    // MARK: 자료 개수와 잠금

    func testLibraryHas68Topics() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "항목").tap()
        let topics = QA.collect(app, pattern: #"label: '(?:[^']*?, )?(\d\.\d\.\d{1,2}), "#)
        XCTAssertEqual(topics.count, 68, "항목 수: \(topics.keys.sorted())")
        XCTAssertFalse(topics.values.contains { $0.contains("Pro에서 열림") }, "늘 무료라던 항목에 잠금이 있다")
    }

    func testLibraryHas100MistakesAndTenAreFree() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실수").tap()
        XCTAssertTrue(QA.button(app, startsWith: "전체").waitForExistence(timeout: 5))
        let mistakes = QA.collect(app, pattern: #"label: '(\d{1,3}), "#, maxSwipes: 60)
        XCTAssertEqual(mistakes.count, 100, "실수 수: \(mistakes.keys.compactMap { Int($0) }.sorted())")
        let free = mistakes.filter { !$0.value.contains("Pro에서 열림") }.keys.compactMap { Int($0) }.sorted()
        XCTAssertEqual(free, Array(1...10), "무료 실수가 약속(10편)과 다르다")
    }

    func testLibraryHas7PrinciplesAnd5LabsWithToolbarLabFree() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "원칙").tap()
        let principles = QA.collect(app, pattern: #"label: '(8\.1\.\d), "#, maxSwipes: 12)
        XCTAssertEqual(principles.count, 7, "원칙 수: \(principles.keys.sorted())")
        XCTAssertFalse(principles.values.contains { $0.contains("Pro에서 열림") }, "늘 무료라던 원칙에 잠금이 있다")
        QA.close(app)

        QA.button(app, startsWith: "실습실").tap()
        let names = ["툴바 배치", "스크롤 엣지", "텍스트 잘림", "탭바 구성", "시트 디텐트"]
        for (index, name) in names.enumerated() {
            let row = QA.button(app, startsWith: name)
            XCTAssertTrue(row.waitForExistence(timeout: 5), "실습실 '\(name)' 이 없다")
            XCTAssertEqual(row.label.contains("Pro"), index != 0, "실습실 '\(name)' 의 잠금이 약속과 다르다")
        }
        QA.button(app, startsWith: names[1]).tap()
        XCTAssertTrue(QA.paywallShown(app), "잠긴 실습실을 눌러도 요금 안내가 뜨지 않는다")
        QA.close(app)
        QA.button(app, startsWith: names[0]).tap()
        XCTAssertTrue(QA.text(app, containing: "전체 화면으로 실행").waitForExistence(timeout: 5), "툴바 실습실이 열리지 않는다")
        QA.record(app, "core-lab-toolbar", in: self)
    }

    // MARK: 자료 속 화면이 열리고 돌아온다

    func testTopicMistakePrincipleDetailsOpenAndReturn() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "항목").tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1.1.1")).firstMatch.tap()
        let example = QA.button(app, startsWith: "예제 보기")
        XCTAssertTrue(example.waitForExistence(timeout: 5), "항목 상세에 예제 화면이 없다")
        example.tap(); sleep(2)
        QA.record(app, "core-topic-example", in: self)
        XCTAssertEqual(app.state, .runningForeground)
        QA.back(app); sleep(1)
        QA.record(app, "core-topic-after-example-back", in: self)
        app.terminate()

        let again = start()
        QA.tab(again, 2)
        QA.button(again, startsWith: "실수").tap()
        QA.button(again, startsWith: "1, ").tap()
        XCTAssertTrue(QA.text(again, containing: "고치면").waitForExistence(timeout: 5), "실수 상세에 '고치면' 이 없다")
        XCTAssertTrue(QA.text(again, containing: "그때는 왜").exists, "실수 상세에 '그때는 왜' 가 없다")
        let retro = QA.button(again, startsWith: "회고 읽기")
        XCTAssertTrue(retro.exists, "회고로 가는 길이 없다")
        retro.tap(); sleep(2)
        QA.record(again, "core-mistake-retro", in: self)
        QA.back(again); QA.back(again)
        let locked = QA.button(again, startsWith: "11, ")
        QA.scrollTo(locked, in: again)
        locked.tap()
        XCTAssertTrue(QA.paywallShown(again), "잠긴 실수를 눌러도 요금 안내가 뜨지 않는다")
        QA.close(again)
    }

    // MARK: 퀴즈

    /// 퀴즈 첫 화면의 "푼 문제" 수. 숫자는 그 글 바로 앞 줄에 있다.
    private func solvedCount(_ app: XCUIApplication) -> Int? {
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 6), "퀴즈 첫 화면에 '푼 문제' 가 없다")
        let lines = app.debugDescription.split(separator: "\n").filter { $0.contains("StaticText") }.map(String.init)
        guard let index = lines.firstIndex(where: { $0.contains("label: '푼 문제'") }), index > 0,
              let range = lines[index - 1].range(of: #"label: '(\d+)'"#, options: .regularExpression) else { return nil }
        return Int(lines[index - 1][range].filter(\.isNumber))
    }

    func testQuizFirstChapterAnswersAndKeepsScore() {
        var app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        let before = solvedCount(app)
        XCTAssertNotNil(before, "푼 문제 수를 읽지 못했다")
        let chapter = QA.button(app, startsWith: "1, Toolbar")
        QA.scrollTo(chapter, in: app, max: 5)
        XCTAssertFalse(chapter.label.contains("Pro"), "무료라던 퀴즈 첫 장이 잠겨 있다")
        XCTAssertTrue(QA.button(app, startsWith: "2, Text").label.contains("Pro"), "퀴즈 둘째 장에 잠금 표시가 없다")
        chapter.tap()
        // 첫 문항은 켤 때마다 다르다. 보기의 글이 아니라 자리로 찾는다(문항 번호 아래 첫 넓은 단추).
        XCTAssertTrue(QA.text(app, containing: "1 / 12").waitForExistence(timeout: 6), "퀴즈 문항이 뜨지 않는다")
        sleep(1)
        QA.record(app, "core-quiz-question", in: self)
        // 그림 넷 가운데 고르는 문항은 보기가 좁은 카드다(넓은 단추만 찾으면 그 문항이 첫 문항일 때 놓친다).
        let option = app.buttons.allElementsBoundByIndex.first { $0.isHittable && $0.frame.width > 150 && $0.frame.height > 40 && $0.frame.minY > 180 }
        XCTAssertNotNil(option, "퀴즈 문항에 고를 보기가 없다")
        option?.tap()
        XCTAssertTrue(app.buttons["다음 문제"].waitForExistence(timeout: 4), "답을 골라도 해설과 다음 문제가 나오지 않는다")
        XCTAssertTrue(app.staticTexts["정답"].exists || app.staticTexts["오답"].exists, "답을 골라도 맞았는지 알려 주지 않는다")
        app.buttons["다음 문제"].tap()
        XCTAssertTrue(QA.text(app, containing: "2 / 12").waitForExistence(timeout: 4), "다음 문제로 넘어가지 않는다")
        app.terminate()
        app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        XCTAssertEqual(solvedCount(app), (before ?? 0) + 1, "다시 켜니 푼 문제 수가 남아 있지 않다")
    }

    // MARK: 노트 내보내기 · 다시 하기

    func testNotesExportOffersTextAndMarkdown() {
        let learned = marker("export")
        let app = start()
        QA.button(app, startsWith: "3, ").tap()
        XCTAssertTrue(app.buttons["lesson.next"].waitForExistence(timeout: 10), "레슨 3 이 열리지 않았다")
        for _ in 0..<4 { advance(app) }
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText(learned)
        app.buttons["lesson.next"].tap()
        if QA.paywallShown(app, timeout: 3) { QA.close(app) }
        sleep(1)
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: learned).waitForExistence(timeout: 6), "배운 것이 노트 탭에 쌓이지 않았다")
        let export = app.buttons["내보내기"]
        XCTAssertTrue(export.exists, "노트 탭에 내보내기가 없다")
        export.tap(); sleep(2)
        QA.record(app, "core-notes-export", in: self)
        XCTAssertTrue(QA.text(app, containing: "마크다운").exists || QA.text(app, containing: "Markdown").exists, "마크다운 파일로 내보내는 길이 없다")
        XCTAssertTrue(QA.text(app, containing: "텍스트").exists || QA.text(app, containing: "복사").exists, "텍스트로 내보내는 길이 없다")
    }

    // MARK: 설정

    func testSettingsRowsOpenAndReturn() {
        let rows: [(String, String)] = [
            ("피드백 보내기", "문의 유형"), ("Siri와 단축어", "이어서 학습하기"), ("백업 및 복원", "지금 백업"),
            ("앞으로 만들 기능", "만들고 있어요"), ("함께 쓰는 앱", "다른 앱"), ("사용법 다시 보기", "건너뛰기"),
            ("새로운 기능", ""), ("Pro로 모두 열기", "평생 이용권"), ("개발자 응원하기", "응원하기"),
        ]
        for (row, evidence) in rows {
            let app = start()
            app.buttons["설정"].tap()
            let target = QA.button(app, startsWith: row)
            _ = target.waitForExistence(timeout: 4)
            QA.scrollTo(target, in: app, max: 5)
            XCTAssertTrue(target.exists && target.isHittable, "설정에 '\(row)' 줄이 없다")
            let before = app.debugDescription.count
            target.tap(); sleep(2)
            QA.record(app, "settings-\(row)", in: self, tree: evidence.isEmpty)
            XCTAssertEqual(app.state, .runningForeground, "'\(row)' 을 누르니 앱이 죽었다")
            if evidence.isEmpty {
                XCTAssertNotEqual(app.debugDescription.count, before, "'\(row)' 을 눌러도 화면이 그대로다")
            } else {
                XCTAssertTrue(QA.text(app, containing: evidence).waitForExistence(timeout: 4), "'\(row)' 을 눌러도 그 화면이 뜨지 않는다")
            }
            app.terminate()
        }
    }
}
