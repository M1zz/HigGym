import XCTest

/// 릴리즈노트의 "큰 글자에서도 글이 잘리지 않아요" 를 본다.
/// 시스템 설정은 건드리지 않고, 이 앱에만 큰 글자 크기를 실행 인자로 준다(-UIPreferredContentSizeCategoryName).
/// 잘림은 그림으로 보고, 시험은 "큰 글자에서도 레슨을 끝까지 할 수 있고 쓴 글이 노트에 쌓이는가" 를 단언한다.
@MainActor
final class QALargeTextTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ language: String, size: String = "UICTContentSizeCategoryAccessibilityL") -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: QA.bundleID)
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", QA.locales[language] ?? "en_US",
                               "-UIPreferredContentSizeCategoryName", size]
        app.launch()
        QA.enter(app)
        return app
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "big-\(name).png"; attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func stepValue(_ app: XCUIApplication) -> String {
        let ko = app.otherElements["진행 단계"], en = app.otherElements.matching(NSPredicate(format: "value MATCHES %@", ".*[0-9].*5.*")).firstMatch
        return ((ko.exists ? ko.value : en.value) as? String) ?? ""
    }

    private func walk(_ language: String) {
        let learned = "QAbig\(Int(Date().timeIntervalSince1970) % 1_000_000)"
        var app = launch(language)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "\(language): 큰 글자에서 첫 화면이 뜨지 않는다")
        shot("\(language)-01-course")

        let row = QA.button(app, startsWith: "1, ")
        XCTAssertTrue(row.waitForExistence(timeout: 5) && row.isHittable, "\(language): 큰 글자에서 레슨 1 줄을 누를 수 없다")
        row.tap()
        let next = app.buttons["lesson.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10), "\(language): 큰 글자에서 레슨 1 이 열리지 않는다")
        // 단계는 다음 단추의 글이 바뀌는 것으로 센다(언어와 무관). 레슨에 처음 들어가면 뜨는 말풍선이 첫 누름을 먹을 수 있다.
        sleep(1)
        shot("\(language)-02-lesson-step1")
        var advanced = 0, taps = 0
        while advanced < 4, taps < 8 {
            let before = next.label
            next.tap(); taps += 1; sleep(1)
            if next.exists, next.label != before {
                advanced += 1
                shot("\(language)-02-lesson-step\(advanced + 1)")
            }
        }
        XCTAssertEqual(advanced, 4, "\(language): 큰 글자에서 다음 단추를 \(taps)번 눌러도 다섯째 단계에 닿지 않는다")
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "\(language): 큰 글자에서 배운 것 입력칸이 없다")
        editor.tap(); editor.typeText(learned)
        shot("\(language)-02-lesson-step5-typed")
        XCTAssertTrue(next.isHittable, "\(language): 큰 글자에서 자판이 뜨면 마치기 단추가 가려진다")
        next.tap(); sleep(2)
        shot("\(language)-03-after-finish")
        // 첫 편을 마치면 요금 안내가 뜬다: 큰 글자에서도 닫을 수 있어야 한다.
        if !app.tabBars.firstMatch.isHittable { QA.close(app); sleep(1) }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 6) && app.tabBars.firstMatch.isHittable,
                      "\(language): 큰 글자에서 레슨을 마친 뒤 뜬 화면을 닫을 길이 없다")
        QA.tab(app, 1)
        XCTAssertTrue(QA.text(app, containing: learned).waitForExistence(timeout: 6), "\(language): 큰 글자에서 배운 것이 노트에 쌓이지 않았다")
        shot("\(language)-04-notes")
        QA.tab(app, 2); sleep(1)
        shot("\(language)-05-library")
        app.terminate()

        // 자료 다섯 칸의 첫 화면(그림만)
        for index in 0..<5 {
            app = launch(language)
            QA.tab(app, 2); sleep(1)
            let tiles = app.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 && $0.frame.minY > 150 }
                .sorted { $0.frame.minY < $1.frame.minY }
            guard index < tiles.count else { XCTFail("\(language): 큰 글자에서 자료의 \(index + 1)째 칸이 없다"); app.terminate(); continue }
            QA.scrollTo(tiles[index], in: app, max: 6)
            tiles[index].tap(); sleep(2)
            shot("\(language)-06-library-\(index + 1)")
            XCTAssertEqual(app.state, .runningForeground, "\(language): 큰 글자에서 자료 \(index + 1)째 칸이 죽었다")
            app.terminate()
        }

        // 요금 안내와 설정(그림만. 결제 단추는 누르지 않는다)
        app = launch(language)
        let locked = QA.button(app, startsWith: "4, ")
        QA.scrollTo(locked, in: app, max: 6)
        locked.tap(); sleep(2)
        shot("\(language)-07-paywall")
        app.swipeUp(); sleep(1)
        shot("\(language)-07-paywall-2")
        app.terminate()
        app = launch(language)
        app.navigationBars.buttons.firstMatch.tap(); sleep(2)
        shot("\(language)-08-settings")
        XCTAssertEqual(app.state, .runningForeground)
        app.terminate()
    }

    func testLargeTextKorean() { walk("ko") }
    func testLargeTextEnglishUS() { walk("en-US") }
}
