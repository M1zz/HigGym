import XCTest

/// 지난 QA 가 "못 한 것" 으로 남긴 곳을 본다. 무료 상태, 실제 사용자처럼 켠다.
/// (실습실 자리에 넣기 · 고르개 · 생성된 코드, 샘플 앱의 새 노트와 밀어서 지우기, 영어 첫 안내의 모든 장, 항목 여러 개의 예제)
@MainActor
final class QAMoreTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start(_ language: String = "ko") -> XCUIApplication {
        let app = QA.launch(language: language, scripted: false)
        QA.enter(app)
        return app
    }

    private func marker(_ tag: String) -> String { "QA\(tag)\(Int(Date().timeIntervalSince1970) % 1_000_000)" }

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

    /// 조금씩만 밀어 요소가 눌릴 자리에 오게 한다(QA.scrollTo 의 한 번 밀기는 실습실에서 지나쳐 버린다).
    private func nudge(_ element: XCUIElement, in app: XCUIApplication, max: Int = 14) {
        var tries = 0
        func visible() -> Bool { element.exists && element.isHittable && element.frame.maxY < app.frame.height - 60 && element.frame.minY > 120 }
        while tries < max, !visible() {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.40))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
            tries += 1
        }
    }

    private func hittableButtonLabels(_ app: XCUIApplication) -> [String] {
        app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.map(\.label)
    }

    // MARK: 실습실: 자리에 직접 넣으면 판정이 따라오고, 고르개와 생성된 코드가 반응한다

    func testLabSlotAddChangesVerdictAndCodeOpens() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실습실").tap()
        QA.button(app, startsWith: "툴바 배치").tap()
        XCTAssertTrue(app.buttons["전체 화면으로 실행"].waitForExistence(timeout: 6), "툴바 실습실이 열리지 않는다")

        func verdict() -> [String] { labels(app, from: "실시간 판정", to: "생성된 SwiftUI 코드") }
        func empties() -> Int { app.staticTexts.matching(identifier: "비어 있음").count }

        let clear = app.buttons["비우기"]
        // 비우기는 미리 놓인 구성 줄의 오른쪽 끝에 있다: 그 줄을 옆으로 민다
        let preset = QA.button(app, startsWith: "액션 하나")
        nudge(preset, in: app)
        for _ in 0..<4 where !clear.isHittable { QA.button(app, startsWith: "고빈도는 하단").swipeLeft(); usleep(500_000) }
        QA.record(app, "more-lab-before-clear", in: self)
        XCTAssertTrue(clear.isHittable, "비우기 단추에 닿을 수 없다")
        clear.tap(); sleep(1)
        XCTAssertEqual(empties(), 4, "비우기를 눌렀는데 네 자리가 모두 비지 않았다")
        let cleared = verdict()

        // 첫 자리(왼쪽 상단)의 추가를 눌러 나온 것 가운데 첫째를 넣는다
        let addButton = app.buttons.matching(NSPredicate(format: "label == %@", "추가")).firstMatch
        nudge(addButton, in: app)
        let before = Set(hittableButtonLabels(app))
        addButton.tap(); sleep(1)
        QA.record(app, "more-lab-add-menu", in: self)
        let offered = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && !before.contains($0.label) && !$0.label.isEmpty }
        XCTAssertFalse(offered.isEmpty, "추가를 눌러도 넣을 것이 나오지 않는다")
        let picked = offered.first?.label ?? ""
        offered.first?.tap(); sleep(1)
        QA.record(app, "more-lab-added", in: self)
        XCTAssertEqual(empties(), 3, "'\(picked)' 을 넣었는데 빈 자리 수가 줄지 않았다")
        let added = verdict()
        XCTAssertNotEqual(added, cleared, "자리에 '\(picked)' 을 넣었는데 실시간 판정이 그대로다")

        // 제목 표시 방식 고르개
        let inline = app.segmentedControls.buttons["Inline"]
        nudge(inline, in: app)
        XCTAssertTrue(inline.isHittable, "제목 표시 방식 고르개에 닿을 수 없다")
        inline.tap(); sleep(1)
        XCTAssertTrue(inline.isSelected, "Inline 을 눌렀는데 고르개가 바뀌지 않는다")
        let drawer = app.segmentedControls.buttons["Drawer"]
        drawer.tap(); sleep(1)
        XCTAssertTrue(drawer.isSelected, "검색 배치 Drawer 를 눌렀는데 고르개가 바뀌지 않는다")
        let afterPickers = verdict()

        // 생성된 SwiftUI 코드를 편다
        let code = app.buttons["생성된 SwiftUI 코드"]
        nudge(code, in: app)
        XCTAssertTrue(code.isHittable, "생성된 SwiftUI 코드 줄에 닿을 수 없다")
        let size = app.debugDescription.count
        code.tap(); sleep(1)
        app.swipeUp()
        QA.record(app, "more-lab-code", in: self)
        XCTAssertTrue(QA.text(app, containing: "toolbar").exists || QA.text(app, containing: "Toolbar").exists,
                      "생성된 SwiftUI 코드를 펴도 코드가 보이지 않는다 (계층 \(size) → \(app.debugDescription.count))")
        let note = XCTAttachment(string: "비움:\n\(cleared.joined(separator: "\n"))\n\n넣음(\(picked)):\n\(added.joined(separator: "\n"))\n\n고르개 뒤:\n\(afterPickers.joined(separator: "\n"))")
        note.name = "more-lab-verdicts.txt"; note.lifetime = .keepAlways
        add(note)
    }

    // MARK: 샘플 앱: 새 노트를 쓰면 목록에 생기고, 밀어서 지우면 사라진다

    func testSampleAppNewNoteAppearsAndSwipeDeletes() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        QA.button(app, startsWith: "샘플 앱 뜯어보기").tap()
        XCTAssertTrue(QA.button(app, startsWith: "목록의 행").waitForExistence(timeout: 6), "샘플 앱이 뜨지 않는다")
        QA.close(app); sleep(1)                               // 결정 목록 시트

        let new = app.buttons["새 노트"]
        XCTAssertTrue(new.waitForExistence(timeout: 4) && new.isHittable, "샘플 앱의 새 노트 단추에 닿을 수 없다")
        new.tap(); sleep(1)
        QA.record(app, "more-sample-new-note", in: self)
        let text = marker("note")
        let field = app.textFields.allElementsBoundByIndex.last { $0.isHittable } ?? app.textViews.allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(field, "새 노트에 글을 쓸 칸이 없다")
        field?.tap(); field?.typeText(text)
        let done = app.buttons.matching(NSPredicate(format: "label IN %@", ["완료", "저장"])).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(done, "새 노트에 완료 단추가 없다")
        done?.tap(); sleep(1)
        QA.record(app, "more-sample-after-new", in: self)
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4), "새 노트를 쓰고 완료했는데 목록에 없다")

        row.swipeLeft(); sleep(1)
        QA.record(app, "more-sample-swiped", in: self)
        let delete = app.buttons.matching(NSPredicate(format: "label IN %@", ["삭제", "지우기"])).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(delete, "행을 왼쪽으로 밀어도 삭제가 나오지 않는다")
        delete?.tap(); sleep(1)
        XCTAssertFalse(row.exists, "밀어서 지웠는데 목록에 남아 있다")

        let back = app.buttons["돌아가기"]
        XCTAssertTrue(back.exists && back.isHittable, "샘플 앱에서 돌아갈 단추가 없다")
        back.tap()
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 5), "샘플 앱에서 퀴즈로 돌아오지 않는다")
    }

    // MARK: 영어 첫 안내: 모든 장에 한글이 없고, 끝까지 넘기면 앱으로 돌아온다

    func testEnglishTourAllPagesTranslatedAndEnds() {
        let app = start("en-US")
        app.navigationBars.buttons.firstMatch.tap()
        _ = app.collectionViews.firstMatch.waitForExistence(timeout: 5)
        let rows = app.collectionViews.firstMatch.buttons.allElementsBoundByIndex.filter { $0.frame.width > 250 }.sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertGreaterThan(rows.count, 3, "설정의 줄이 모자라다")
        let entry = rows[3].label
        rows[3].tap(); sleep(2)
        QA.record(app, "more-en-tour-opened", in: self)

        let hangul = try! NSRegularExpression(pattern: "[가-힣]")
        var found: [String] = []
        var pages = 0
        for page in 1...8 {
            // 안내가 닫히고 설정으로 돌아왔으면 끝
            // 안내 장에는 Skip 이 있고(마지막 장은 없을 수 있다), 아래쪽에 넓은 단추 하나가 다음으로 넘긴다
            if app.buttons[entry].exists, app.buttons[entry].isHittable { break }
            let advance = app.buttons.allElementsBoundByIndex.last { $0.isHittable && $0.frame.width > 250 && $0.frame.minY > app.frame.height * 0.8 }
            guard let advance else { break }
            pages = page
            QA.record(app, "more-en-tour-\(page)", in: self)
            for line in app.debugDescription.split(separator: "\n") {
                let text = String(line)
                if hangul.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil { found.append("[\(page)장] \(text.trimmingCharacters(in: .whitespaces))") }
            }
            advance.tap(); sleep(1)
        }
        QA.record(app, "more-en-tour-end", in: self)
        let note = XCTAttachment(string: "장 수 \(pages)\n" + found.joined(separator: "\n"))
        note.name = "more-en-tour-findings.txt"; note.lifetime = .keepAlways
        add(note)
        XCTAssertGreaterThanOrEqual(pages, 2, "첫 안내가 한 장을 넘어가지 않는다")
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(found.isEmpty, "영어 첫 안내에 한글 \(found.count)줄")
        // 막다른 화면이 아니어야 한다: 설정 목록이나 탭 막대로 돌아온다
        QA.close(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 6) || app.collectionViews.firstMatch.exists, "첫 안내를 끝까지 넘긴 뒤 돌아갈 곳이 없다")
    }

    // MARK: 항목 여러 개: 목록의 여러 자리에서 골라도 예제가 열리고 돌아온다

    func testTopicsAcrossTheListOpenExampleAndReturn() {
        var opened: [String] = []
        for swipes in [1, 4, 7, 10] {
            let app = start()
            QA.tab(app, 2)
            QA.button(app, startsWith: "항목").tap(); sleep(1)
            for _ in 0..<swipes { app.swipeUp() }
            sleep(1)
            // 항목은 가로로 넘기는 카드다. 이름에 든 번호(3.1.1)로 가려낸다.
            let rows = app.buttons.matching(NSPredicate(format: "label MATCHES %@", #".*\d\.\d\.\d+.*"#)).allElementsBoundByIndex
                .filter { $0.isHittable && $0.frame.minY > 180 && $0.frame.maxY < 800 && $0.frame.minX >= 0 && $0.frame.maxX <= app.frame.width }
            QA.record(app, "more-topic-\(swipes)-list", in: self)
            guard let row = rows.first else { XCTFail("항목 목록을 \(swipes)번 민 자리에 줄이 없다"); return }
            let name = row.label
            row.tap()
            let example = QA.button(app, startsWith: "예제 보기")
            XCTAssertTrue(example.waitForExistence(timeout: 5), "항목 '\(name)' 에 예제 화면이 없다")
            XCTAssertTrue(app.staticTexts["그림의 부위를 눌러보세요"].exists, "항목 '\(name)' 에 그림 안내가 없다")
            QA.scrollTo(example, in: app, max: 2)
            example.tap(); sleep(2)
            QA.close(app); sleep(1)
            QA.record(app, "more-topic-\(swipes)-example", in: self, tree: false)
            XCTAssertEqual(app.state, .runningForeground, "항목 '\(name)' 의 예제에서 앱이 죽었다")
            let back = app.buttons.matching(identifier: "돌아가기").allElementsBoundByIndex.last { $0.isHittable }
            XCTAssertNotNil(back, "항목 '\(name)' 의 예제에 돌아갈 단추가 없다")
            back?.tap(); sleep(1)
            XCTAssertTrue(example.waitForExistence(timeout: 4), "항목 '\(name)' 의 예제에서 돌아오지 않는다")
            opened.append(name)
            app.terminate()
        }
        let note = XCTAttachment(string: opened.joined(separator: "\n"))
        note.name = "more-topics-opened.txt"; note.lifetime = .keepAlways
        add(note)
        XCTAssertEqual(Set(opened).count, 4, "서로 다른 항목 넷을 열지 못했다: \(opened)")
    }
}
