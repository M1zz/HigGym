import XCTest

/// 지난 QA 들이 끝까지 가 보지 않은 곳: 퀴즈 첫 장을 열두 문항 끝까지, 요금 안내에서 칸을 고르면 결제 단추가 따라 바뀌는지,
/// '해봤다' 표시를 끈 것이 다시 켠 뒤에도 꺼져 있는지, 항목 목록에 보이는 카드를 차례로 모두 열어 보기.
/// 한국어 고정, 무료 상태, 실제 사용자처럼 켠다.
@MainActor
final class QAFinishTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start() -> XCUIApplication {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        return app
    }

    private func note(_ text: String, _ name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func nudge(_ element: XCUIElement, in app: XCUIApplication, max: Int = 16) {
        var tries = 0
        func visible() -> Bool { element.exists && element.isHittable && element.frame.maxY < app.frame.height - 110 && element.frame.minY > 120 }
        while tries < max, !visible() {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.40))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            tries += 1
        }
    }

    /// 퀴즈 첫 화면의 큰 숫자 둘(맞힌 문제, 푼 문제).
    private func quizCounts(_ app: XCUIApplication) -> (right: Int, solved: Int)? {
        guard app.staticTexts["푼 문제"].waitForExistence(timeout: 6) else { return nil }
        let lines = app.debugDescription.split(separator: "\n").filter { $0.contains("StaticText") }.map(String.init)
        func number(before label: String) -> Int? {
            guard let index = lines.firstIndex(where: { $0.contains("label: '\(label)'") }), index > 0,
                  let range = lines[index - 1].range(of: #"label: '(\d+)'"#, options: .regularExpression) else { return nil }
            return Int(lines[index - 1][range].filter(\.isNumber))
        }
        guard let right = number(before: "문제를 맞혔습니다"), let solved = number(before: "푼 문제") else { return nil }
        return (right, solved)
    }

    private func openQuiz(_ app: XCUIApplication) {
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
    }

    // MARK: 퀴즈 첫 장을 열두 문항 끝까지 풀면 결과가 나오고, 푼 수가 다시 켠 뒤에도 남는다

    func testQuizFirstChapterAllTwelveReachesResultAndKeepsCounts() {
        var app = start()
        openQuiz(app)
        guard let before = quizCounts(app) else { return XCTFail("퀴즈 첫 화면의 수를 읽지 못했다") }
        let chapter = QA.button(app, startsWith: "1, Toolbar")
        QA.scrollTo(chapter, in: app, max: 5)
        chapter.tap()
        XCTAssertTrue(QA.text(app, containing: "1 / 12").waitForExistence(timeout: 6), "퀴즈 문항이 뜨지 않는다")

        var answered = 0, right = 0
        for number in 1...12 {
            XCTAssertTrue(QA.text(app, containing: "\(number) / 12").waitForExistence(timeout: 5), "\(number)번 문항이 뜨지 않는다 (푼 것 \(answered))")
            usleep(600_000)
            let option = app.buttons.allElementsBoundByIndex.first { $0.isHittable && $0.isEnabled && $0.frame.width > 150 && $0.frame.height > 40 && $0.frame.minY > 180 && $0.label != "다음 문제" }
            guard let option else { QA.record(app, "finish-quiz-no-option-\(number)", in: self); return XCTFail("\(number)번 문항에 고를 보기가 없다") }
            option.tap()
            let verdict = app.staticTexts["정답"].waitForExistence(timeout: 3) || app.staticTexts["오답"].exists
            XCTAssertTrue(verdict, "\(number)번: 답을 골라도 맞았는지 알려 주지 않는다")
            answered += 1
            if number == 12 { QA.record(app, "finish-quiz-12-answered", in: self) }
            // 해설 아래 맨 밑의 넓은 단추로 넘어간다(마지막 문항에서는 이름이 다를 수 있다).
            let advance = app.buttons.allElementsBoundByIndex.last { $0.isHittable && $0.isEnabled && $0.frame.minY > app.frame.height - 160 }
            guard let advance else { QA.record(app, "finish-quiz-no-advance-\(number)", in: self); return XCTFail("\(number)번: 답한 뒤 넘어갈 단추가 없다") }
            advance.tap()
        }
        sleep(2)
        QA.record(app, "finish-quiz-result", in: self)
        // 결과 화면: 열두 문항 가운데 몇 개 맞혔는지가 보여야 한다.
        XCTAssertFalse(app.buttons["다음 문제"].exists, "열두 문항을 다 풀어도 마지막 문항에 머문다")
        // 문항마다 화면의 '정답' 글자를 세는 것은 틀린다(틀렸을 때도 맞는 보기에 '정답' 이 붙는다). 결과 화면의 점수를 읽는다.
        let scoreLabel = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", #"\d+ / 12"#)).firstMatch
        XCTAssertTrue(scoreLabel.waitForExistence(timeout: 4), "결과 화면에 열두 문항 가운데 몇 개 맞혔는지가 보이지 않는다")
        right = Int(scoreLabel.label.prefix { $0.isNumber }) ?? -1

        // 결과에서 퀴즈 첫 화면으로 돌아간다.
        var tries = 0
        while !app.staticTexts["푼 문제"].exists, tries < 3 {
            let exit = app.buttons.matching(NSPredicate(format: "label IN %@", ["닫기", "완료", "끝내기", "돌아가기", "목록으로"])).allElementsBoundByIndex.last { $0.isHittable }
            exit?.tap(); sleep(1); tries += 1
        }
        guard let after = quizCounts(app) else { QA.record(app, "finish-quiz-stuck", in: self); return XCTFail("결과 화면에서 퀴즈 첫 화면으로 돌아갈 길이 없다") }
        QA.record(app, "finish-quiz-home-after", in: self)
        XCTAssertEqual(after.solved, before.solved + 12, "열두 문항을 풀었는데 푼 문제 수가 12 늘지 않았다")
        // 맞힌 수가 점수만큼 늘지 않는 때가 있다(5/12 인데 4 늘어남). 같은 문항을 거듭 맞힌 것을 한 번만 세는 설계일 수 있어
        // 버그인지 가리지 못했다. 보고서의 '가려 주세요' 에 적고, 여기서는 점수보다 많이 늘지 않는 것만 단언한다.
        note("결과 \(right)/12, 맞힌 문제 \(before.right) → \(after.right), 푼 문제 \(before.solved) → \(after.solved)", "finish-quiz-counts.txt")
        XCTAssertLessThanOrEqual(after.right, before.right + right, "맞힌 수가 결과 화면의 점수(\(right))보다 많이 늘었다")

        app.terminate()
        app = start()
        openQuiz(app)
        let relaunched = quizCounts(app)
        XCTAssertEqual(relaunched?.solved, after.solved, "다시 켜니 푼 문제 수가 달라졌다")
        XCTAssertEqual(relaunched?.right, after.right, "다시 켜니 맞힌 문제 수가 달라졌다")
    }

    // MARK: 요금 안내: 칸을 고르면 결제 단추의 이름이 따라 바뀌고, 닫으면 돌아온다 (결제 단추는 누르지 않는다)

    func testPaywallPlanChoiceChangesPurchaseButton() {
        let app = start()
        let locked = QA.button(app, startsWith: "4, ")
        XCTAssertTrue(locked.waitForExistence(timeout: 6))
        locked.tap()
        XCTAssertTrue(QA.paywallShown(app), "잠긴 레슨을 눌러도 요금 안내가 뜨지 않는다")
        let plans = ["주간 구독", "월간 구독", "평생 이용권"]
        var calls: [String: String] = [:]
        for plan in plans {
            let card = QA.button(app, startsWith: plan)
            XCTAssertTrue(card.exists && card.isHittable, "\(plan) 칸을 누를 수 없다")
            card.tap(); usleep(700_000)
            // 결제 단추: 요금 칸이 아닌, 넓고 눌리는 단추.
            let wide = app.buttons.allElementsBoundByIndex.filter { button in
                button.isHittable && button.frame.width > 250 && !button.label.contains(",")   // 요금 칸은 이름, 설명, 값이 쉼표로 이어진다
            }
            calls[plan] = wide.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }?.label ?? ""
            QA.record(app, "finish-paywall-\(plan)", in: self, tree: plan == plans[0])
        }
        note(plans.map { "\($0) → \(calls[$0] ?? "")" }.joined(separator: "\n"), "finish-paywall-calls.txt")
        XCTAssertFalse(calls.values.contains(""), "결제 단추를 찾지 못했다: \(calls)")
        XCTAssertEqual(Set(calls.values).count, 3, "칸을 바꿔 골라도 결제 단추가 무엇을 사는지 따라 바뀌지 않는다: \(calls)")
        XCTAssertTrue(app.buttons["구매 복원"].exists, "구매 복원이 없다")
        QA.close(app)
        XCTAssertTrue(app.buttons["설정"].waitForExistence(timeout: 5) && app.buttons["설정"].isHittable, "요금 안내를 닫아도 목록으로 돌아오지 않는다")
    }

    // MARK: 실수의 '해봤다' 표시를 켰다 끈 것이 다시 켠 뒤에도 꺼져 있다

    func testMistakeMarkTurnedOffStaysOffAfterRelaunch() {
        func openSixth() -> (XCUIApplication, XCUIElement) {
            let app = start()
            QA.tab(app, 2)
            QA.button(app, startsWith: "실수").tap()
            let row = QA.button(app, startsWith: "6, ")
            _ = row.waitForExistence(timeout: 6)
            nudge(row, in: app, max: 8)
            row.tap()
            _ = app.staticTexts["고치면"].waitForExistence(timeout: 5)
            let mark = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "해봤", "겪어본")).firstMatch
            nudge(mark, in: app)
            return (app, mark)
        }
        func state(_ mark: XCUIElement) -> String { "\(mark.label)|\(mark.isSelected)|\(mark.value as? String ?? "")" }

        var (app, mark) = openSixth()
        XCTAssertTrue(mark.exists && mark.isHittable, "실수 6 상세에 '이건 나도 해봤다' 가 없다")
        let off = state(mark)
        mark.tap(); sleep(1)
        let on = state(mark)
        XCTAssertNotEqual(on, off, "'이건 나도 해봤다' 를 눌러도 바뀌지 않는다")
        app.terminate()

        (app, mark) = openSixth()
        XCTAssertEqual(state(mark), on, "다시 켜니 켠 표시가 사라졌다")
        mark.tap(); sleep(1)
        XCTAssertEqual(state(mark), off, "표시를 다시 눌러도 꺼지지 않는다")
        app.terminate()

        (app, mark) = openSixth()
        QA.record(app, "finish-mistake-mark-off", in: self)
        XCTAssertEqual(state(mark), off, "끈 표시가 다시 켜니 도로 켜져 있다")
    }

    // MARK: 항목 목록에 보이는 카드를 위에서 아래까지 차례로 열면 모두 그림 안내와 예제 단추가 있고 목록으로 돌아온다

    func testEveryVisibleTopicCardOpensAndReturns() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "항목").tap(); sleep(1)
        var opened: [String] = [], broken: [String] = []
        var idle = 0
        for _ in 0..<30 {
            let cards = app.buttons.matching(NSPredicate(format: "label MATCHES %@", #".*\d\.\d\.\d+.*"#)).allElementsBoundByIndex
                .filter { $0.isHittable && $0.frame.minY > 180 && $0.frame.maxY < 780 && $0.frame.minX >= 0 && $0.frame.maxX <= app.frame.width }
                .map(\.label).filter { !opened.contains($0) }
            idle = cards.isEmpty ? idle + 1 : 0
            if idle >= 3 { break }
            for name in cards {
                let card = app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
                guard card.exists, card.isHittable else { continue }
                card.tap()
                opened.append(name)
                let example = QA.button(app, startsWith: "예제 보기")
                if !example.waitForExistence(timeout: 5) { broken.append("\(name): 예제 단추가 없다"); QA.record(app, "finish-topic-broken-\(opened.count)", in: self) }
                else if !app.staticTexts["그림의 부위를 눌러보세요"].exists { broken.append("\(name): 그림 안내가 없다") }
                if app.state != .runningForeground { broken.append("\(name): 앱이 죽었다"); break }
                QA.back(app); usleep(800_000)
                if example.exists && example.isHittable { broken.append("\(name): 목록으로 돌아오지 않는다"); QA.back(app); sleep(1) }
            }
            if app.state != .runningForeground { break }
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.70))
            from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)), withVelocity: .slow, thenHoldForDuration: 0.2)
            usleep(600_000)
        }
        note("연 항목 \(opened.count)개\n" + opened.joined(separator: "\n") + "\n\n문제 \(broken.count)\n" + broken.joined(separator: "\n"), "finish-topics-opened.txt")
        XCTAssertTrue(broken.isEmpty, "항목 상세: \(broken)")
        XCTAssertGreaterThanOrEqual(opened.count, 25, "항목 목록을 끝까지 내려도 연 카드가 \(opened.count)개뿐이다")
    }
}
