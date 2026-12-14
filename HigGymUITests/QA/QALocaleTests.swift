import XCTest

/// 언어마다 주요 화면을 돌며 그림을 남기고, 번역 안 된 글과 날것의 키를 찾는다.
/// 문구가 아니라 자리(몇 번째 줄 · 몇 번째 탭)와 식별자로 화면을 찾는다.
/// 화면마다 앱을 새로 켠다: 닫는 단추의 이름이 언어마다 달라 돌아오는 길을 문구로 찾지 않기 위해서다.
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
        app.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 && $0.frame.minY > 150 && $0.frame.maxY < 840 && $0.isHittable }
            .sorted { $0.frame.minY < $1.frame.minY }
    }

    private func open(_ language: String) -> XCUIApplication {
        let app = QA.launch(language: language, scripted: false)
        QA.enter(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "\(language): 첫 화면이 뜨지 않는다")
        return app
    }

    private func openSettings(_ app: XCUIApplication) {
        app.navigationBars.buttons.firstMatch.tap()
        _ = app.collectionViews.firstMatch.waitForExistence(timeout: 5)
    }

    private func tour(_ language: String) {
        var app = open(language)
        scan(app, "01-course", language: language)

        // 레슨 1 의 다섯 단계(마치지는 않는다)
        QA.button(app, startsWith: "1, ").tap()
        let next = app.buttons["lesson.next"]
        if next.waitForExistence(timeout: 8) {
            for step in 0..<5 {
                sleep(1)
                scan(app, "02-lesson-step\(step + 1)", language: language)
                // 레슨은 지난번에 멈춘 단계에서 다시 열린다. 먼저 끝나 버렸으면(다음 단추 없음) 더 누르지 않는다.
                if step < 4, next.exists { next.tap(); usleep(600_000) }
            }
        } else { XCTFail("\(language): 레슨 1 이 열리지 않는다") }
        app.terminate()

        // 잠긴 레슨 → 요금 안내(결제 단추는 누르지 않는다)
        app = open(language)
        QA.button(app, startsWith: "4, ").tap(); sleep(2)
        scan(app, "03-paywall", language: language)
        app.swipeUp(); scan(app, "03-paywall-2", language: language)
        app.terminate()

        app = open(language)
        QA.tab(app, 1); sleep(1)
        scan(app, "04-notes", language: language)
        QA.tab(app, 2); sleep(1)
        scan(app, "05-library", language: language)
        app.terminate()

        // 자료 다섯 칸(항목 · 실수 · 원칙 · 실습실 · 퀴즈)과 그 안의 첫 줄
        for index in 0..<5 {
            app = open(language)
            QA.tab(app, 2); sleep(1)
            let tiles = rows(app)
            guard index < tiles.count else { XCTFail("\(language): 자료의 \(index + 1)째 칸이 없다"); app.terminate(); continue }
            tiles[index].tap(); sleep(2)
            scan(app, "06-library-\(index + 1)", language: language)
            // 퀴즈(다섯째)의 첫 줄은 샘플 앱이라 그대로 두고, 나머지는 첫 줄의 상세까지 본다.
            if let first = rows(app).first {
                first.tap(); sleep(2)
                scan(app, "07-library-\(index + 1)-detail", language: language)
            }
            XCTAssertEqual(app.state, .runningForeground, "\(language): 자료 \(index + 1)째 칸에서 앱이 죽었다")
            app.terminate()
        }

        // 설정 첫 화면 · 둘째 화면
        app = open(language)
        openSettings(app)
        scan(app, "08-settings", language: language)
        app.swipeUp(); sleep(1)
        scan(app, "08-settings-2", language: language)
        app.terminate()

        // 설정의 줄들: 위에서부터 세어 사용법 다시 보기(4) · 새로운 기능(5) · 피드백(6) · Siri와 단축어(8). 리뷰 남기기(7)는 바깥으로 나가 누르지 않는다.
        for (name, index) in [("onboarding", 3), ("whatsnew", 4), ("feedback", 5), ("siri", 7)] {
            app = open(language)
            openSettings(app)
            let buttons = app.collectionViews.firstMatch.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 }.sorted { $0.frame.minY < $1.frame.minY }
            guard index < buttons.count else { XCTFail("\(language): 설정의 \(index + 1)째 줄이 없다"); app.terminate(); continue }
            QA.scrollTo(buttons[index], in: app, max: 2)
            buttons[index].tap(); sleep(2)
            scan(app, "09-settings-\(name)", language: language)
            XCTAssertEqual(app.state, .runningForeground, "\(language): 설정 \(name) 에서 앱이 죽었다")
            app.terminate()
        }

        // 버전 글(2026.50.1 (20)) 바로 위 줄이 백업, 바로 아래 줄이 앞으로 만들 기능
        for (name, above) in [("backup", true), ("roadmap", false)] {
            app = open(language)
            openSettings(app)
            app.swipeUp(); sleep(1)
            let version = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", #"\d{4}\.\d+\.\d+ \(\d+\)"#)).firstMatch
            guard version.exists else { XCTFail("\(language): 설정에 버전 글이 없다"); app.terminate(); continue }
            let y = version.frame.midY
            let buttons = app.collectionViews.firstMatch.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 && $0.isHittable }
            let target = above ? buttons.filter { $0.frame.maxY < y }.max { $0.frame.maxY < $1.frame.maxY }
                               : buttons.filter { $0.frame.minY > y }.min { $0.frame.minY < $1.frame.minY }
            guard let target else { XCTFail("\(language): 설정 \(name) 줄을 찾지 못했다"); app.terminate(); continue }
            target.tap(); sleep(2)
            scan(app, "09-settings-\(name)", language: language)
            XCTAssertEqual(app.state, .runningForeground, "\(language): 설정 \(name) 에서 앱이 죽었다")
            app.terminate()
        }

        let report = XCTAttachment(string: findings.joined(separator: "\n"))
        report.name = "loc-\(language)-findings.txt"; report.lifetime = .keepAlways
        add(report)
        XCTAssertTrue(findings.isEmpty, "\(language): 번역 안 된 글 · 날것의 키 \(findings.count)줄 (loc-\(language)-findings.txt)")
    }

    func testTourKorean() { tour("ko") }
    func testTourEnglishUS() { tour("en-US") }
}
