import XCTest

/// 지난 QA 들이 "못 한 것" · "사람이 볼 것" 으로 남긴 곳:
/// 큰 글자 요금 안내에서 값을 볼 수 있는가(이번에는 요금 칸이 든 좁은 틈을 직접 민다),
/// 항목 목록에서 옆으로 넘겨야 보이는 카드, 퀴즈의 오답 복습.
/// 무료 상태, 실제 사용자처럼 켠다.
@MainActor
final class QAGapTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private struct Seen { let type: String; let frame: CGRect; let label: String }

    /// 화면 계층을 한 번만 읽어 종류 · 자리 · 이름을 뽑는다(요소마다 묻는 것보다 훨씬 빠르다).
    private func scan(_ app: XCUIApplication, types: Set<String>) -> [Seen] {
        let regex = try! NSRegularExpression(pattern: #"^\s*(\w+), (?:0x[0-9a-f]+, )?\{\{(-?[\d.]+), (-?[\d.]+)\}, \{(-?[\d.]+), (-?[\d.]+)\}\}.*?label: '([^']*)'"#)
        var found: [Seen] = []
        for line in app.debugDescription.split(separator: "\n") {
            let text = String(line)
            guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { continue }
            func part(_ index: Int) -> String { String(text[Range(match.range(at: index), in: text)!]) }
            guard types.contains(part(1)) else { continue }
            let numbers = (2...5).map { Double(part($0)) ?? 0 }
            found.append(Seen(type: part(1), frame: CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]), label: part(6)))
        }
        return found
    }

    private func note(_ text: String, _ name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func point(_ app: XCUIApplication, _ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }

    // MARK: 큰 글자 요금 안내: 요금 칸이 든 자리를 밀면 세 요금의 값을 모두 볼 수 있다 (결제 단추는 누르지 않는다)

    private func paywallPrices(_ language: String, size: String, tag: String) {
        let app = XCUIApplication(bundleIdentifier: QA.bundleID)
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", QA.locales[language] ?? "en_US",
                               "-UIPreferredContentSizeCategoryName", size]
        app.launch()
        QA.enter(app)
        let locked = QA.button(app, startsWith: "4, ")
        XCTAssertTrue(locked.waitForExistence(timeout: 10), "\(tag): 레슨 4 줄이 없다")
        QA.scrollTo(locked, in: app, max: 6)
        locked.tap(); sleep(2)
        let width = app.frame.width, height = app.frame.height

        // 값은 '$' 가 든 글자다(시뮬레이터의 시험용 상품). 요금 칸은 '$' 가 든 단추.
        let first = scan(app, types: ["Button", "StaticText"])
        let plans = first.filter { $0.type == "Button" && $0.label.contains("$") }
        XCTAssertEqual(plans.count, 3, "\(tag): 요금 안내에 요금 칸이 셋이 아니다: \(plans.map(\.label))")
        // 결제 단추: 아래에 붙어 있는 넓은 단추('$' 없음). 그 위쪽이 요금 칸이 밀리는 자리다.
        let purchase = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.width > width * 0.6 && !$0.label.contains("$") && !$0.label.contains(",") }
            .max { $0.frame.minY < $1.frame.minY }
        guard let purchase else { QA.record(app, "gap-\(tag)-no-purchase", in: self); return XCTFail("\(tag): 결제 단추를 찾지 못했다") }
        let floor = purchase.frame.minY
        let top: CGFloat = 110
        QA.record(app, "gap-\(tag)-0", in: self, tree: false)

        var shown: Set<String> = [], log: [String] = ["결제 단추 '\(purchase.label)' 위쪽 y=\(Int(floor)), 화면 높이 \(Int(height)): 요금 칸이 보이는 틈 \(Int(floor - top))pt"]
        func look(_ step: Int) {
            for text in scan(app, types: ["StaticText"]) where text.label.contains("$") {
                // 값 글자가 통째로 틈 안에 들어와 있어야 읽힌다.
                if text.frame.minY >= top - 4, text.frame.maxY <= floor + 2, text.frame.minX >= 0, text.frame.maxX <= width { shown.insert(text.label) }
            }
            log.append("\(step)번 민 뒤 읽을 수 있던 값: \(shown.sorted())")
        }
        look(0)
        var step = 0
        // 값이 건너뛰어지지 않게 틈의 절반보다 조금씩만 민다.
        let stride = max(40, (floor - top) * 0.4)
        while shown.count < 3, step < 40 {
            step += 1
            // 틈 안에서만 민다(결제 단추 아래에서 시작하면 밀리지 않는다).
            point(app, width / 2, floor - 24).press(forDuration: 0.05, thenDragTo: point(app, width / 2, floor - 24 - stride), withVelocity: .slow, thenHoldForDuration: 0.2)
            usleep(500_000)
            look(step)
            if step <= 4 { QA.record(app, "gap-\(tag)-\(step)", in: self, tree: false) }
        }
        QA.record(app, "gap-\(tag)-end", in: self)
        note(log.joined(separator: "\n"), "gap-\(tag)-prices.txt")
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertEqual(shown.count, 3, "\(tag): 큰 글자 요금 안내에서 요금 칸 자리를 \(step)번 밀어도 값 셋을 다 볼 수 없다. 본 값: \(shown.sorted())")
        // 처음 뜬 화면에서 값이 하나도 안 보이면 값을 모르고 결제 단추를 누르게 된다.
        XCTAssertFalse(log[1].hasSuffix("[]"), "\(tag): 요금 안내가 처음 뜬 화면에 값이 하나도 보이지 않는다 (틈 \(Int(floor - top))pt)")
    }

    func testLargestTextPaywallShowsPricesKorean() { paywallPrices("ko", size: "UICTContentSizeCategoryAccessibilityXXXL", tag: "ko-ax5") }
    func testLargestTextPaywallShowsPricesEnglishUS() { paywallPrices("en-US", size: "UICTContentSizeCategoryAccessibilityXXXL", tag: "en-US-ax5") }
    func testLargeTextPaywallShowsPricesKorean() { paywallPrices("ko", size: "UICTContentSizeCategoryAccessibilityL", tag: "ko-ax1") }
    func testDefaultTextPaywallShowsPricesKorean() { paywallPrices("ko", size: "UICTContentSizeCategoryL", tag: "ko-default") }

    // MARK: 항목: 옆으로 넘겨야 보이는 카드도 모두 열리고 목록으로 돌아온다

    func testTopicCardsHiddenToTheSideOpenAndReturn() {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        QA.tab(app, 2)
        QA.button(app, startsWith: "항목").tap(); sleep(1)
        let width = app.frame.width
        let number = try! NSRegularExpression(pattern: #"\d\.\d\.\d+"#)
        func key(_ label: String) -> String? {
            guard let match = number.firstMatch(in: label, range: NSRange(label.startIndex..., in: label)) else { return nil }
            return String(label[Range(match.range, in: label)!])
        }
        func cards() -> [Seen] {
            scan(app, types: ["Button"]).filter { key($0.label) != nil && $0.frame.minY > 180 && $0.frame.minY < 760 && $0.frame.height > 80 }
        }
        func whole(_ card: Seen) -> Bool { card.frame.minX >= 0 && card.frame.maxX <= width }

        var all: Set<String> = [], plain: Set<String> = [], opened: [String] = [], broken: [String] = []
        var idle = 0
        for _ in 0..<40 {
            let before = all.count
            let now = cards()
            for card in now { all.insert(key(card.label)!); if whole(card) { plain.insert(key(card.label)!) } }
            // 줄마다(같은 높이의 카드 묶음) 옆으로 넘기며 새로 드러난 카드를 연다.
            let rows = Set(now.map { Int($0.frame.minY.rounded()) }).sorted()
            for row in rows {
                var swipes = 0
                while swipes < 8 {
                    let line = cards().filter { abs(Int($0.frame.minY.rounded()) - row) <= 3 }
                    guard let sample = line.first else { break }
                    for card in line { all.insert(key(card.label)!) }
                    let fresh = line.filter { whole($0) && !plain.contains(key($0.label)!) && !opened.contains(key($0.label)!) }
                    if let card = fresh.first, let id = key(card.label) {
                        point(app, card.frame.midX, card.frame.minY + 60).tap()
                        opened.append(id)
                        let example = QA.button(app, startsWith: "예제 보기")
                        if !example.waitForExistence(timeout: 5) { broken.append("\(id): 예제 단추가 없다"); QA.record(app, "gap-topic-broken-\(id)", in: self) }
                        if app.state != .runningForeground { broken.append("\(id): 앱이 죽었다"); break }
                        if opened.count == 1 { QA.record(app, "gap-topic-side-first", in: self, tree: false) }
                        QA.back(app); usleep(900_000)
                        if example.exists && example.isHittable { broken.append("\(id): 목록으로 돌아오지 않는다"); QA.back(app); sleep(1) }
                        continue
                    }
                    // 새로 열 것이 없으면 줄을 옆으로 넘긴다. 넘겨도 보이는 카드가 그대로면 줄의 끝이다.
                    swipes += 1
                    let wholeBefore = Set(line.filter(whole).map(\.label))
                    let y = sample.frame.minY + 60
                    point(app, width * 0.85, y).press(forDuration: 0.05, thenDragTo: point(app, width * 0.25, y), withVelocity: .slow, thenHoldForDuration: 0.2)
                    usleep(500_000)
                    let wholeAfter = Set(cards().filter { abs(Int($0.frame.minY.rounded()) - row) <= 3 }.filter(whole).map(\.label))
                    if wholeAfter == wholeBefore { break }
                }
                if app.state != .runningForeground { break }
            }
            if app.state != .runningForeground { break }
            idle = all.count == before ? idle + 1 : 0
            if idle >= 3 { break }
            point(app, width / 2, 640).press(forDuration: 0.05, thenDragTo: point(app, width / 2, 300), withVelocity: .slow, thenHoldForDuration: 0.2)
            usleep(600_000)
        }
        note("본 항목 \(all.count)개, 넘기지 않고 보이던 것 \(plain.count)개, 옆으로 넘겨 연 것 \(opened.count)개\n\(opened.joined(separator: " "))\n\n못 본 것 없이 모두: \(all.sorted().joined(separator: " "))\n\n문제 \(broken.count)\n\(broken.joined(separator: "\n"))", "gap-topics-side.txt")
        XCTAssertTrue(broken.isEmpty, "옆으로 넘긴 항목 상세: \(broken)")
        XCTAssertEqual(all.count, 68, "항목 목록을 끝까지 내리고 옆으로 넘기며 본 항목이 68개가 아니다")
        XCTAssertEqual(Set(opened).union(plain).count, 68, "항목 68개 가운데 화면에 통째로 드러나지 않는 것이 있다")
    }

    // MARK: 퀴즈 오답 복습: 틀린 문항 수만큼 문항이 나오고, 답하면 맞았는지 알려 주고, 퀴즈로 돌아온다

    func testQuizWrongAnswerReviewOpensWithThatManyQuestions() {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 6), "퀴즈 첫 화면이 뜨지 않는다")

        func answer() -> Bool {
            usleep(600_000)
            let option = app.buttons.allElementsBoundByIndex.first { $0.isHittable && $0.isEnabled && $0.frame.width > 150 && $0.frame.height > 40 && $0.frame.minY > 180 && $0.label != "다음 문제" }
            guard let option else { return false }
            option.tap()
            return app.staticTexts["정답"].waitForExistence(timeout: 3) || app.staticTexts["오답"].exists
        }
        func home() {
            var tries = 0
            while !app.staticTexts["푼 문제"].exists, tries < 4 {
                let exit = app.buttons.matching(NSPredicate(format: "label IN %@", ["닫기", "완료", "끝내기", "돌아가기", "목록으로"])).allElementsBoundByIndex.last { $0.isHittable }
                if let exit { exit.tap() } else { QA.back(app) }
                sleep(1); tries += 1
            }
        }

        var review = QA.button(app, startsWith: "오답 복습")
        if !review.exists {
            // 틀린 것이 아직 없으면 첫 장을 풀어 만든다(앞 시험에 기대지 않는다).
            let chapter = QA.button(app, startsWith: "1, Toolbar")
            QA.scrollTo(chapter, in: app, max: 6)
            chapter.tap()
            for index in 1...12 {
                guard QA.text(app, containing: "\(index) / 12").waitForExistence(timeout: 5), answer() else { break }
                let advance = app.buttons.allElementsBoundByIndex.last { $0.isHittable && $0.isEnabled && $0.frame.minY > app.frame.height - 160 }
                advance?.tap()
            }
            sleep(2); home()
            review = QA.button(app, startsWith: "오답 복습")
        }
        QA.scrollTo(review, in: app, max: 8)
        guard review.exists, review.isHittable else { QA.record(app, "gap-review-missing", in: self); return XCTFail("틀린 문항이 있는데 퀴즈 첫 화면에 오답 복습이 없다") }
        let label = review.label
        let promised = Int(label.replacingOccurrences(of: "오답 복습", with: "").prefix { $0 == " " || $0.isNumber }.filter(\.isNumber)) ?? -1
        XCTAssertGreaterThan(promised, 0, "오답 복습 줄에서 문항 수를 읽지 못했다: \(label)")
        QA.record(app, "gap-review-home", in: self, tree: false)
        review.tap()
        XCTAssertFalse(QA.paywallShown(app, timeout: 2), "잠금 표시가 없는 오답 복습을 누르니 요금 안내가 뜬다")
        let counter = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", #"1 / \d+"#)).firstMatch
        guard counter.waitForExistence(timeout: 6) else { QA.record(app, "gap-review-not-open", in: self); return XCTFail("오답 복습을 눌러도 문항이 뜨지 않는다") }
        let total = Int(counter.label.split(separator: "/").last?.filter(\.isNumber) ?? "") ?? -1
        QA.record(app, "gap-review-question", in: self)
        XCTAssertTrue(answer(), "오답 복습 문항에서 답을 골라도 맞았는지 알려 주지 않는다")
        note("줄에 적힌 수 \(promised), 실제 문항 수 \(total) (\(label))", "gap-review-counts.txt")
        XCTAssertEqual(total, promised, "오답 복습 줄은 \(promised)문항이라는데 실제로는 \(total)문항이 나온다")
        home()
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 4), "오답 복습에서 퀴즈 첫 화면으로 돌아갈 길이 없다")
    }
}
