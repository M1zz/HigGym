import XCTest

/// QA 시험이 함께 쓰는 도구. 앱은 번들 식별자로 찾는다(시험 타겟이 앱에 묶여 있지 않아도 돌게).
@MainActor
enum QA {
    static let bundleID = "com.leeo.higgym"

    static let locales = ["ko": "ko_KR", "en-US": "en_US", "en": "en_US"]

    /// 앱을 켠다. `scripted` 가 참이면 첫 실행 안내가 뜨지 않게 HG_UITEST 를 준다(기존 화면 시험과 같은 방법).
    static func launch(language: String = "ko", scripted: Bool = true, env: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: bundleID)
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locales[language] ?? "en_US"]
        var environment = env
        if scripted { environment["HG_UITEST"] = "1" }
        app.launchEnvironment = environment
        app.launch()
        return app
    }

    /// 화면 계층과 스크린샷을 결과 묶음에 남긴다.
    static func record(_ app: XCUIApplication, _ name: String, in test: XCTestCase, tree: Bool = true) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "\(name).png"
        shot.lifetime = .keepAlways
        test.add(shot)
        if tree {
            let text = XCTAttachment(string: app.debugDescription)
            text.name = "\(name).txt"
            text.lifetime = .keepAlways
            test.add(text)
        }
    }

    static func tab(_ app: XCUIApplication, _ index: Int) {
        let button = app.tabBars.buttons.element(boundBy: index)
        XCTAssertTrue(button.waitForExistence(timeout: 15), "탭 막대가 보이지 않는다")
        button.tap()
    }
}

@MainActor
extension QA {
    /// 첫 실행 안내와 말풍선을 치운다(있을 때만).
    static func enter(_ app: XCUIApplication) {
        for label in ["건너뛰기", "Skip"] {
            let skip = app.buttons[label]
            if skip.waitForExistence(timeout: 2) { skip.tap(); break }
        }
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 10)
        let tipClose = app.buttons.matching(identifier: "xmark").firstMatch
        if tipClose.waitForExistence(timeout: 2), tipClose.isHittable { tipClose.tap() }
    }

    static func button(_ app: XCUIApplication, startsWith prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    static func text(_ app: XCUIApplication, containing fragment: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", fragment, fragment)).firstMatch
    }

    /// 요소가 눌릴 수 있는 자리에 올 때까지 위로 민다.
    static func scrollTo(_ element: XCUIElement, in app: XCUIApplication, max: Int = 14) {
        var tries = 0
        while tries < max, !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow); tries += 1 }
    }
}

@MainActor
extension QA {
    /// 페이월이 떠 있는가(세 가지 요금 칸으로 판단한다. ko 고정).
    static func paywallShown(_ app: XCUIApplication, timeout: TimeInterval = 4) -> Bool {
        button(app, startsWith: "평생 이용권").waitForExistence(timeout: timeout)
    }

    /// 지금 맨 위에 뜬 화면의 닫기 단추를 누른다. 결제 단추는 건드리지 않는다.
    static func close(_ app: XCUIApplication) {
        let candidates = app.buttons.matching(NSPredicate(format: "label IN %@", ["닫기", "Close"])).allElementsBoundByIndex
        if let top = candidates.last(where: { $0.isHittable }) { top.tap() }
    }

    static func back(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.exists, back.isHittable { back.tap() } else { close(app) }
    }

    /// 목록을 끝까지 밀며 화면 계층에서 정규식에 걸리는 줄을 모은다(게으르게 그리는 목록의 개수 세기).
    static func collect(_ app: XCUIApplication, pattern: String, maxSwipes: Int = 40) -> [String: String] {
        let regex = try! NSRegularExpression(pattern: pattern)
        var found: [String: String] = [:]
        var idle = 0
        for _ in 0..<maxSwipes {
            let before = found.count
            for line in app.debugDescription.split(separator: "\n") where line.contains("Button") {
                let text = String(line)
                if let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                   let range = Range(match.range(at: 1), in: text) {
                    found[String(text[range])] = text
                }
            }
            idle = found.count == before ? idle + 1 : 0
            if idle >= 2 { break }
            app.swipeUp()
        }
        return found
    }
}
