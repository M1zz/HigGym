import XCTest

/// 지난 QA 가 누르지 않은 곳: 피드백 양식의 칸, 실수 고르개와 상세의 길, 샘플 앱의 편집 · 노트 열기,
/// 파일에서 가져오기, 실습실의 루트 화면 스위치. 한국어 고정, 무료 상태, 실제 사용자처럼 켠다.
@MainActor
final class QAExtraTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func start() -> XCUIApplication {
        let app = QA.launch(scripted: false)
        QA.enter(app)
        return app
    }

    private func openSettingsRow(_ app: XCUIApplication, _ name: String) {
        app.buttons["설정"].tap()
        let row = QA.button(app, startsWith: name)
        _ = row.waitForExistence(timeout: 4)
        QA.scrollTo(row, in: app, max: 5)
        XCTAssertTrue(row.exists && row.isHittable, "설정에 '\(name)' 줄이 없다")
        row.tap()
    }

    private func staticLabels(_ app: XCUIApplication) -> Set<String> {
        let regex = try! NSRegularExpression(pattern: "label: '([^']*)'")
        var found: Set<String> = []
        for line in app.debugDescription.split(separator: "\n") where line.contains("StaticText") {
            let text = String(line)
            if let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let range = Range(match.range(at: 1), in: text) {
                found.insert(String(text[range]))
            }
        }
        return found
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

    // MARK: 피드백: 끝까지 내리면 보내기 단추에 손이 닿는다

    func testFeedbackSendButtonIsReachableAtBottom() {
        let app = start()
        openSettingsRow(app, "피드백 보내기")
        XCTAssertTrue(QA.text(app, containing: "문의 유형").waitForExistence(timeout: 5), "피드백 양식이 뜨지 않는다")
        for _ in 0..<6 { app.swipeUp() }
        sleep(1)
        QA.record(app, "extra-feedback-bottom", in: self)
        let send = app.buttons.matching(NSPredicate(format: "label == %@", "피드백 보내기")).allElementsBoundByIndex.last
        XCTAssertNotNil(send, "피드백 양식에 보내기 단추가 없다")
        guard let send else { return }
        let bar = app.tabBars.firstMatch
        if bar.exists {
            let covered = send.frame.intersection(bar.frame)
            XCTAssertTrue(covered.isNull || covered.height < 4,
                          "끝까지 내려도 보내기 단추(\(send.frame))가 탭 막대(\(bar.frame)) 밑에 깔린다")
        }
        XCTAssertLessThan(send.frame.maxY, app.frame.height, "보내기 단추가 화면 밖에 있다")
    }

    // MARK: 피드백: 비어 있으면 못 보내고, 적으면 보낼 수 있게 된다(보내지는 않는다)

    func testFeedbackSendEnablesOnlyAfterWriting() {
        let app = start()
        openSettingsRow(app, "피드백 보내기")
        XCTAssertTrue(QA.text(app, containing: "문의 유형").waitForExistence(timeout: 5), "피드백 양식이 뜨지 않는다")
        func send() -> XCUIElement? { app.buttons.matching(NSPredicate(format: "label == %@", "피드백 보내기")).allElementsBoundByIndex.last }
        XCTAssertNotNil(send(), "피드백 양식에 보내기 단추가 없다")
        XCTAssertFalse(send()!.isEnabled, "아무것도 적지 않았는데 보내기가 눌린다")

        let suggestion = app.buttons["기능 제안"]
        suggestion.tap(); usleep(600_000)
        XCTAssertTrue(suggestion.isSelected, "문의 유형을 눌러도 바뀌지 않는다")
        QA.record(app, "extra-feedback-suggestion", in: self)
        app.buttons["버그 신고"].tap(); usleep(600_000)
        XCTAssertTrue(app.buttons["버그 신고"].isSelected, "문의 유형이 버그 신고로 돌아오지 않는다")

        let kind = app.buttons["그 밖의 문제"]
        QA.scrollTo(kind, in: app, max: 3)
        kind.tap()
        let when = app.textFields.firstMatch
        nudge(when, in: app, max: 6)
        when.tap(); when.typeText("QA 확인 중")
        let what = app.textViews.matching(NSPredicate(format: "label == %@", "어떤 일이 일어났나요?")).firstMatch
        XCTAssertTrue(what.exists, "'어떤 일이 일어났나요?' 칸이 없다")
        what.tap(); what.typeText("QA 가 양식을 확인하는 글입니다. 보내지 않습니다.")
        sleep(1)
        QA.record(app, "extra-feedback-filled", in: self)
        XCTAssertTrue(send()?.isEnabled ?? false, "유형 · 언제 · 무슨 일을 다 적었는데도 보내기가 눌리지 않는다")
        // 보내지 않고 나간다.
    }

    // MARK: 실수: 갈래를 고르면 그 수만큼만 남고, 상세에서 근거 항목으로 건너갔다 돌아온다

    func testMistakeCategoryNarrowsListAndDetailLinksToTopic() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실수").tap()
        let chip = QA.button(app, startsWith: "손이 안 닿는 자리")
        XCTAssertTrue(chip.waitForExistence(timeout: 6), "실수 목록에 갈래 고르개가 없다")
        let expected = Int(chip.label.filter(\.isNumber)) ?? -1
        chip.tap(); sleep(1)
        XCTAssertTrue(chip.isSelected, "갈래를 눌러도 골라지지 않는다")
        QA.record(app, "extra-mistakes-filtered", in: self)
        let rows = QA.collect(app, pattern: #"label: '(\d+), "#)
        XCTAssertEqual(rows.count, expected, "갈래 '\(chip.label)' 을 골랐는데 줄이 \(rows.count)개다: \(rows.keys.sorted())")
        app.terminate()

        let again = start()
        QA.tab(again, 2)
        QA.button(again, startsWith: "실수").tap()
        let fifth = QA.button(again, startsWith: "5, ")
        XCTAssertTrue(fifth.waitForExistence(timeout: 6), "실수 5번이 없다")
        nudge(fifth, in: again, max: 6)
        fifth.tap()
        XCTAssertTrue(again.staticTexts["고치면"].waitForExistence(timeout: 5), "실수 5번의 상세가 뜨지 않는다")
        XCTAssertTrue(again.staticTexts["그때는 왜 그게 맞아 보였나"].exists, "실수 상세에 '그때는 왜' 가 없다")
        let link = QA.button(again, startsWith: "1.1.3, ")
        nudge(link, in: again)
        XCTAssertTrue(link.exists && link.isHittable, "실수 상세에서 근거 항목에 닿을 수 없다")
        link.tap(); sleep(2)
        QA.record(again, "extra-mistake-linked-topic", in: self)
        XCTAssertTrue(QA.button(again, startsWith: "예제 보기").waitForExistence(timeout: 5) || again.staticTexts["그림의 부위를 눌러보세요"].exists,
                      "실수의 근거 항목을 눌러도 그 항목이 열리지 않는다")
        QA.back(again); sleep(1)
        XCTAssertTrue(again.staticTexts["근거가 되는 본문 항목"].waitForExistence(timeout: 5), "근거 항목에서 실수 상세로 돌아오지 않는다")
    }

    // MARK: 실수: '이건 나도 해봤다' 표시가 다시 켠 뒤에도 남는다

    func testMistakeIDidThisMarkSurvivesRelaunch() {
        func openFifth() -> (XCUIApplication, XCUIElement) {
            let app = start()
            QA.tab(app, 2)
            QA.button(app, startsWith: "실수").tap()
            let fifth = QA.button(app, startsWith: "5, ")
            _ = fifth.waitForExistence(timeout: 6)
            nudge(fifth, in: app, max: 6)      // 한 쪽씩 미는 scrollTo 는 5번을 지나쳐 버린다
            fifth.tap()
            _ = app.staticTexts["고치면"].waitForExistence(timeout: 5)
            // 누르면 이름이 '이건 나도 해봤다' ↔ '겪어본 실수로 표시됨' 으로 바뀐다. 두 이름 모두로 찾는다.
            let mark = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "해봤", "겪어본")).firstMatch
            nudge(mark, in: app)
            return (app, mark)
        }
        func state(_ mark: XCUIElement) -> String { "\(mark.label)|\(mark.isSelected)|\(mark.value as? String ?? "")" }

        var (app, mark) = openFifth()
        QA.record(app, "extra-mistake-before-mark", in: self)
        XCTAssertTrue(mark.exists && mark.isHittable, "실수 상세에 '이건 나도 해봤다' 가 없다")
        let before = state(mark)
        mark.tap(); sleep(1)
        QA.record(app, "extra-mistake-marked", in: self)
        let after = state(mark)
        XCTAssertNotEqual(after, before, "'이건 나도 해봤다' 를 눌러도 아무것도 바뀌지 않는다")
        app.terminate()

        (app, mark) = openFifth()
        XCTAssertTrue(mark.exists, "다시 켜니 표시 단추가 없다")
        XCTAssertEqual(state(mark), after, "다시 켜니 '해봤다' 표시가 처음으로 돌아갔다")
        // 뒤 시험에 남기지 않게 되돌린다.
        mark.tap()
    }

    // MARK: 샘플 앱: 편집을 켜고 끄고, 노트를 열었다 돌아오고, 결정 목록을 다시 연다

    func testSampleAppEditToggleNoteOpensAndDecisionsReopen() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "퀴즈").tap()
        QA.button(app, startsWith: "샘플 앱 뜯어보기").tap()
        XCTAssertTrue(QA.button(app, startsWith: "목록의 행").waitForExistence(timeout: 6), "샘플 앱이 뜨지 않는다")
        QA.close(app); sleep(1)

        let edit = app.buttons["편집"]
        XCTAssertTrue(edit.waitForExistence(timeout: 4) && edit.isHittable, "샘플 앱의 편집 단추에 닿을 수 없다")
        edit.tap(); sleep(1)
        let done = app.buttons.matching(NSPredicate(format: "label == %@", "완료")).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(done, "편집을 눌러도 편집 상태가 되지 않는다")
        QA.record(app, "extra-sample-editing", in: self)
        done?.tap(); sleep(1)
        XCTAssertTrue(edit.exists && edit.isHittable, "완료를 눌러도 편집 상태에서 나오지 않는다")

        let row = QA.button(app, startsWith: "장보기")
        XCTAssertTrue(row.exists && row.isHittable, "샘플 앱 목록에 '장보기' 가 없다")
        let listTexts = staticLabels(app)
        row.tap(); sleep(2)
        QA.record(app, "extra-sample-note-open", in: self)
        XCTAssertNotEqual(staticLabels(app), listTexts, "노트를 눌러도 화면이 그대로다")
        XCTAssertTrue(QA.text(app, containing: "우유").exists, "연 노트에 그 글이 없다")
        // 노트에서 목록으로: 왼쪽 위 뒤로 단추(문구가 아니라 자리로)
        let backs = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.minY < 110 && $0.frame.minX < 120 }
        XCTAssertFalse(backs.isEmpty, "연 노트에서 돌아갈 단추가 없다")
        backs.first?.tap(); sleep(1)
        XCTAssertTrue(row.waitForExistence(timeout: 4) && row.isHittable, "노트에서 목록으로 돌아오지 않는다")

        let why = app.buttons["이 앱은 왜 이렇게 생겼나"]
        XCTAssertTrue(why.exists && why.isHittable, "결정 목록을 다시 여는 단추가 없다")
        why.tap()
        XCTAssertTrue(QA.button(app, startsWith: "목록의 행").waitForExistence(timeout: 5), "결정 목록이 다시 열리지 않는다")
        QA.close(app); sleep(1)
        app.buttons["돌아가기"].tap()
        XCTAssertTrue(app.staticTexts["푼 문제"].waitForExistence(timeout: 5), "샘플 앱에서 퀴즈로 돌아오지 않는다")
    }

    // MARK: 백업: 파일에서 가져오기를 누르면 파일 고르는 창이 뜨고, 취소하면 돌아온다

    func testBackupImportOpensPickerAndCancelReturns() {
        let app = start()
        openSettingsRow(app, "백업 및 복원")
        XCTAssertTrue(app.buttons["지금 백업"].waitForExistence(timeout: 5), "백업 화면이 뜨지 않는다")
        let importRow = QA.button(app, startsWith: "파일에서 가져오기")
        QA.scrollTo(importRow, in: app, max: 3)
        XCTAssertTrue(importRow.exists && importRow.isHittable, "백업 화면에 '파일에서 가져오기' 가 없다")
        importRow.tap(); sleep(3)
        QA.record(app, "extra-backup-import", in: self)
        XCTAssertEqual(app.state, .runningForeground, "파일에서 가져오기를 누르니 앱이 죽었다")
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["취소", "Cancel", "닫기"])).allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(cancel, "파일 고르는 창이 뜨지 않았거나 닫을 길이 없다")
        cancel?.tap(); sleep(1)
        XCTAssertTrue(app.buttons["지금 백업"].waitForExistence(timeout: 5), "파일 고르기를 취소해도 백업 화면으로 돌아오지 않는다")
    }

    // MARK: 실습실: 루트 화면 스위치를 끄면 판정이 달라진다

    func testLabRootSwitchChangesVerdict() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실습실").tap()
        QA.button(app, startsWith: "툴바 배치").tap()
        let preset = QA.button(app, startsWith: "전부 채우기")
        XCTAssertTrue(preset.waitForExistence(timeout: 6), "툴바 실습실이 뜨지 않는다")
        nudge(preset, in: app, max: 6)
        if !preset.isHittable { QA.button(app, startsWith: "도구 + 결정").tap() } else { preset.tap() }
        sleep(1)
        let root = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "루트 화면")).firstMatch
        nudge(root, in: app)
        XCTAssertTrue(root.exists && root.isHittable, "루트 화면 스위치에 닿을 수 없다")
        let value = root.value as? String
        let before = staticLabels(app)
        root.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap(); sleep(1)
        QA.record(app, "extra-lab-root-off", in: self)
        XCTAssertNotEqual(root.value as? String, value, "루트 화면 스위치가 바뀌지 않는다")
        let after = staticLabels(app)
        let note = XCTAttachment(string: "새로 생긴 글:\n\(after.subtracting(before).sorted().joined(separator: "\n"))\n\n사라진 글:\n\(before.subtracting(after).sorted().joined(separator: "\n"))")
        note.name = "extra-lab-root-diff.txt"; note.lifetime = .keepAlways
        add(note)
        XCTAssertNotEqual(after, before, "루트 화면을 꺼도 판정 글이 그대로다")
    }

    // MARK: 실수: 검색하면 맞는 것만 남고, 없는 말이면 비고, 지우면 돌아온다

    func testMistakeSearchNarrowsAndClears() {
        let app = start()
        QA.tab(app, 2)
        QA.button(app, startsWith: "실수").tap()
        XCTAssertTrue(QA.button(app, startsWith: "1, ").waitForExistence(timeout: 6), "실수 목록이 뜨지 않는다")
        func numbered() -> [String] {
            let regex = try! NSRegularExpression(pattern: #"label: '(\d+), "#)
            return app.debugDescription.split(separator: "\n").filter { $0.contains("Button") }.compactMap { line in
                let text = String(line)
                guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let range = Range(match.range(at: 1), in: text) else { return nil }
                return String(text[range])
            }
        }
        let field = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 4) && field.isHittable, "실수 목록에 검색칸이 없다")
        field.tap(); field.typeText("삭제"); sleep(2)
        QA.record(app, "extra-mistake-search", in: self)
        let hits = numbered()
        XCTAssertTrue(hits.contains("7"), "'삭제' 로 찾았는데 7번(삭제 같은 파괴적 액션…)이 없다: \(hits)")
        XCTAssertFalse(hits.contains("2"), "'삭제' 로 찾았는데 상관없는 2번이 그대로 있다: \(hits)")

        let typed = (field.value as? String) ?? "삭제"
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: typed.count + 2))
        field.typeText("zzqqxxkk"); sleep(2)
        QA.record(app, "extra-mistake-search-none", in: self)
        XCTAssertTrue(numbered().isEmpty, "없는 말로 찾았는데 줄이 남아 있다: \(numbered())")

        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10)); sleep(2)
        XCTAssertTrue(numbered().contains("1"), "검색어를 지워도 목록이 돌아오지 않는다")
    }
}
