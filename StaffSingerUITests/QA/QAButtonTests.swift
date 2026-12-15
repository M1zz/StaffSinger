import XCTest

/// 주요 화면의 단추를 하나씩 눌러 반응 없음 · 죽음 · 막다른 화면을 잡는다.
final class QAButtonTests: QABase {

    override func setUp() {
        super.setUp()
        launch()
        clearScore()
    }

    func addTwoNotes() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["D 4"].tap()
        closeKeyboard()
    }

    func testUndoRemovesLastAddedNote() {
        addTwoNotes()
        let undo = app.buttons.matching(identifier: "arrow.uturn.backward").firstMatch
        XCTAssertTrue(undo.exists, "음을 넣은 뒤 되돌리기 단추가 보여야 한다")
        undo.tap(); sleep(1)
        XCTAssertEqual(noteLabels(), ["C 4, 4분음표"])
    }

    func testEditSelectedNoteSemitoneOctaveDelete() {
        addTwoNotes()
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        // 마지막에 넣은 D4 가 골라진 상태
        app.buttons["반음 올리기"].tap(); sleep(1)
        XCTAssertTrue(noteLabels().contains { $0.hasPrefix("D 샵 4") || $0.hasPrefix("E 플랫 4") }, "반음 올리기: \(noteLabels())")
        app.buttons["한 옥타브 올리기"].tap(); sleep(1)
        XCTAssertTrue(noteLabels().contains { $0.contains(" 5,") }, "옥타브 올리기: \(noteLabels())")
        app.buttons.matching(identifier: "trash").firstMatch.tap(); sleep(1)
        XCTAssertEqual(noteLabels(), ["C 4, 4분음표"], "삭제: \(noteLabels())")
    }

    func testTapNoteSelectsIt() {
        addTwoNotes()
        let c = app.buttons["C 4, 4분음표"]
        c.tap(); sleep(1)
        XCTAssertTrue(app.buttons["C 4, 4분음표"].isSelected, "음표를 누르면 골라져야 한다")
    }

    func testPhotoSheetOpensAndCloses() {
        app.buttons.matching(identifier: "camera.viewfinder").firstMatch.tap(); sleep(1)
        XCTAssertTrue(app.buttons["카메라로 촬영 (2마디 맞춤)"].exists)
        XCTAssertTrue(app.buttons["사진 보관함에서 선택"].exists)
        app.otherElements["PopoverDismissRegion"].firstMatch.tap(); sleep(1)
        XCTAssertFalse(app.buttons["사진 보관함에서 선택"].exists, "바깥을 누르면 닫혀야 한다")
    }

    func testPhotoLibraryPickerOpensAndCancels() {
        app.buttons.matching(identifier: "camera.viewfinder").firstMatch.tap(); sleep(1)
        app.buttons["사진 보관함에서 선택"].tap(); sleep(3)
        shot("photo-library")
        // 시스템 사진 고르기 창: 취소가 있어야 돌아올 수 있다
        let cancel = app.buttons.matching(NSPredicate(format: "label IN {'취소', 'Cancel'}")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "사진 고르기 창에 돌아갈 길이 없다")
        cancel.tap(); sleep(1)
        XCTAssertTrue(playButton.exists)
    }

    func testDictationSheetOpensAndCancels() {
        app.buttons.matching(identifier: "music.mic").firstMatch.tap(); sleep(2)
        XCTAssertTrue(app.buttons["말하기 시작"].exists)
        XCTAssertFalse(app.buttons["악보에 넣기"].isEnabled, "아무것도 안 받았을 때는 넣기가 꺼져 있어야 한다")
        app.buttons["4분"].tap(); sleep(1)
        XCTAssertTrue(app.buttons["4분"].isSelected)
        app.navigationBars.buttons["취소"].tap(); sleep(1)
        XCTAssertFalse(app.buttons["말하기 시작"].exists, "취소하면 닫혀야 한다")
    }

    func testNoteToolOpensAndCloses() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        XCTAssertTrue(app.buttons["화음"].exists)
        app.buttons.matching(identifier: "chevron.down").firstMatch.tap(); sleep(1)
        XCTAssertFalse(app.buttons["화음"].exists)
    }

    func testSettingsPanelSideAndClose() {
        openSettings()
        let title = app.staticTexts["설정"]
        let x0 = title.frame.minX
        app.buttons.matching(identifier: "rectangle.lefthalf.inset.filled").firstMatch.tap(); sleep(1)
        let x1 = app.staticTexts["설정"].frame.minX
        XCTAssertLessThan(x1, x0, "'왼쪽에 표시' 를 누르면 설정이 왼쪽으로 가야 한다")
        shot("settings-left")
        // 다시 오른쪽으로
        let sideBtn = app.buttons.allElementsBoundByIndex.first { $0.identifier.hasPrefix("rectangle.") }
        sideBtn?.tap(); sleep(1)
        closeSettings()
        XCTAssertFalse(app.staticTexts["설정"].exists, "닫기를 누르면 설정이 닫혀야 한다")
    }

    func testProCardOpensPaywall() {
        openSettings()
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '초견 Pro'")).firstMatch
        XCTAssertTrue(card.exists)
        let before = app.descendants(matching: .any).count
        card.tap()
        sleep(10)
        shot("pro-card")
        // 결제 화면이 뜨면 구독 · 가격 · 닫기 같은 새 요소가 생긴다
        let after = app.descendants(matching: .any).count
        let hasPaywall = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '₩' OR label CONTAINS '/월' OR label CONTAINS '/년' OR label CONTAINS '구독' OR label CONTAINS '무료 체험'")).count > 0
        XCTAssertTrue(hasPaywall || after > before + 5, "초견 Pro 를 눌러도 아무 화면이 뜨지 않는다")
    }

    func testFeedbackOpensSomething() {
        openSettings()
        let fb = app.buttons["피드백 보내기"]
        scrollSettings(to: fb)
        XCTAssertTrue(fb.exists)
        fb.tap(); sleep(3)
        shot("feedback")
        XCTAssertFalse(fb.isHittable && app.staticTexts["설정"].exists && app.buttons["피드백 보내기"].isHittable && app.state == .runningForeground && app.windows.count == 1,
                       "피드백 보내기를 눌러도 아무 일이 없다")
    }

    func testSettingsBottomItems() {
        openSettings()
        // 맨 아래까지 내리며 단추 목록을 남긴다(외부 링크 · 전체 지우기는 누르지 않는다)
        for _ in 0..<8 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.8)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.2)))
        }
        sleep(1)
        shot("settings-bottom")
        print("QAINFO settings-bottom \(app.buttons.allElementsBoundByIndex.filter { $0.frame.minX > 500 }.map { $0.label })")
    }

    func testSiriTipShowAll() {
        app.terminate(); app.launch(); sleep(3)
        let all = app.buttons["모두 보기"]
        guard all.exists else { print("QAINFO siri tip not shown"); return }
        all.tap(); sleep(2)
        shot("siri-all")
        let back = app.buttons.matching(NSPredicate(format: "label IN {'완료','닫기','뒤로','Done','Close'} OR identifier == 'xmark'")).firstMatch
        XCTAssertTrue(back.exists, "단축어 '모두 보기' 화면에서 돌아갈 길이 없다")
    }
}
