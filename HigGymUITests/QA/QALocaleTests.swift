import XCTest

/// 언어마다 주요 화면을 돌며 그림을 남기고, 번역 안 된 글과 날것의 키를 찾는다.
/// 문구가 아니라 자리(몇 번째 줄 · 몇 번째 탭)와 식별자로 화면을 찾는다.
@MainActor
final class QALocaleTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private var findings: [String] = []

    /// 화면 계층에서 그 언어가 아닌 글자 · 날것의 키를 찾는다.
    private func scan(_ app: XCUIApplication, _ screen: String, language: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "loc-\(language)-\(screen).png"; shot.lifetime = .keepAlways
        add(shot)
        let hangul = try! NSRegularExpression(pattern: "[가-힣]")
        let rawKey = try! NSRegularExpression(pattern: #"(label|value|placeholderValue): '?[a-z][a-zA-Z0-9]*([._][a-zA-Z0-9]+){2,}'?"#)
        for line in app.debugDescription.split(separator: "\n") {
            let text = String(line)
            guard text.contains("label:") || text.contains("value:") else { continue }
            let range = NSRange(text.startIndex..., in: text)
            if language != "ko", hangul.firstMatch(in: text, range: range) != nil { findings.append("[\(screen)] 한글: \(text.trimmingCharacters(in: .whitespaces))") }
            // 예제 화면 속 파일 이름(report_v2.pdf)은 키가 아니다.
            if rawKey.firstMatch(in: text, range: range) != nil, !text.contains(".pdf") { findings.append("[\(screen)] 키: \(text.trimmingCharacters(in: .whitespaces))") }
        }
    }

    /// 화면 가운데 큰 줄 단추들을 위에서부터.
    private func rows(_ app: XCUIApplication) -> [XCUIElement] {
        app.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 && $0.frame.minY > 150 && $0.frame.maxY < 840 }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    private func leave(_ app: XCUIApplication) {
        let close = app.buttons.matching(NSPredicate(format: "label IN %@", ["닫기", "Close"])).allElementsBoundByIndex.last { $0.isHittable }
        if let close { close.tap() } else { app.navigationBars.buttons.element(boundBy: 0).tap() }
        usleep(800_000)
    }

    private func tour(_ language: String) {
        let app = QA.launch(language: language, scripted: false)
        QA.enter(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "\(language): 첫 화면이 뜨지 않는다")
        scan(app, "01-course", language: language)

        // 레슨 1 의 다섯 단계(마치지는 않는다)
        QA.button(app, startsWith: "1, ").tap()
        let next = app.buttons["lesson.next"]
        if next.waitForExistence(timeout: 8) {
            for step in 0..<5 {
                sleep(1)
                scan(app, "02-lesson-step\(step + 1)", language: language)
                if step < 4 { next.tap(); usleep(600_000) }
            }
            app.buttons.matching(identifier: "xmark").firstMatch.tap()
        } else { XCTFail("\(language): 레슨 1 이 열리지 않는다") }
        sleep(1)

        // 잠긴 레슨 → 요금 안내(결제 단추는 누르지 않는다)
        QA.button(app, startsWith: "4, ").tap(); sleep(2)
        scan(app, "03-paywall", language: language)
        app.swipeUp(); scan(app, "03-paywall-2", language: language)
        leave(app)

        QA.tab(app, 1); sleep(1)
        scan(app, "04-notes", language: language)

        QA.tab(app, 2); sleep(1)
        scan(app, "05-library", language: language)
        // 자료 다섯 칸 가운데 첫 칸(항목)만 연다. 나머지 칸과 설정은 자리로 찾는 법이 불안정해 뺐다(보고서 '못 한 것').
        if let first = rows(app).first {
            first.tap(); sleep(2)
            scan(app, "06-library-1", language: language)
            leave(app)
        } else { XCTFail("\(language): 자료 칸이 없다") }

        let report = XCTAttachment(string: findings.joined(separator: "\n"))
        report.name = "loc-\(language)-findings.txt"; report.lifetime = .keepAlways
        add(report)
        XCTAssertTrue(findings.isEmpty, "\(language): 번역 안 된 글 · 날것의 키 \(findings.count)줄 (loc-\(language)-findings.txt)")
    }

    func testTourKorean() { tour("ko") }
    func testTourEnglishUS() { tour("en-US") }
}
