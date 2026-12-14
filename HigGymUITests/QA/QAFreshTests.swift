import XCTest

/// 새로 깐 앱의 첫 실행을 본다. 앱을 지우고 새로 깐 바로 뒤, 다른 시험보다 먼저 돌려야 뜻이 있다
/// (이미 첫 안내를 넘긴 상태면 건너뛴다).
@MainActor
final class QAFreshTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// 새로 깐 앱을 한국어로 처음 켜면 첫 안내가 뜨고, 모든 장을 끝까지 넘기면 학습 첫 화면에 닿는다.
    func testKoreanFirstRunTourAllPagesThenCourse() throws {
        let app = QA.launch(scripted: false)
        let skip = app.buttons["건너뛰기"]
        guard skip.waitForExistence(timeout: 8) else {
            QA.record(app, "fresh-no-tour", in: self)
            throw XCTSkip("첫 안내가 뜨지 않았다: 새로 깐 상태가 아니다")
        }
        let latin = try! NSRegularExpression(pattern: "label: '[A-Za-z][A-Za-z ,.']{14,}'")
        var english: [String] = []
        var pages = 0
        for page in 1...8 {
            if app.tabBars.firstMatch.exists, app.tabBars.firstMatch.isHittable { break }
            let advance = app.buttons.allElementsBoundByIndex.last { $0.isHittable && $0.frame.width > 250 && $0.frame.minY > app.frame.height * 0.8 }
            guard let advance else { break }
            pages = page
            QA.record(app, "fresh-ko-tour-\(page)", in: self)
            for line in app.debugDescription.split(separator: "\n") {
                let text = String(line)
                if latin.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil { english.append("[\(page)장] \(text.trimmingCharacters(in: .whitespaces))") }
            }
            advance.tap(); sleep(1)
        }
        let note = XCTAttachment(string: "장 수 \(pages)\n" + english.joined(separator: "\n"))
        note.name = "fresh-ko-tour-findings.txt"; note.lifetime = .keepAlways
        add(note)
        XCTAssertGreaterThanOrEqual(pages, 2, "첫 안내가 한 장을 넘어가지 않는다")
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 8), "첫 안내를 끝까지 넘겨도 학습 화면에 닿지 않는다")
        QA.record(app, "fresh-ko-after-tour", in: self)
        XCTAssertTrue(QA.button(app, startsWith: "1, ").waitForExistence(timeout: 5), "첫 안내 뒤 레슨 목록이 보이지 않는다")
        XCTAssertTrue(english.isEmpty, "한국어 첫 안내에 영어 문장 \(english.count)줄")

        // 첫 안내는 한 번만: 다시 켜면 바로 학습 화면이다.
        app.terminate()
        let again = QA.launch(scripted: false)
        XCTAssertTrue(again.tabBars.firstMatch.waitForExistence(timeout: 10), "다시 켜니 첫 화면이 뜨지 않는다")
        XCTAssertFalse(again.buttons["건너뛰기"].exists, "첫 안내를 끝냈는데 다시 켜니 또 뜬다")
    }
}
