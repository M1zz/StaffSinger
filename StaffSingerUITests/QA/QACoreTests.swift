import XCTest

/// 스토어 설명이 약속한 일을 첫 화면부터 끝까지 따라간다.
final class QACoreTests: QABase {

    override func setUp() {
        super.setUp()
        launch()
        clearScore()
        XCTAssertEqual(notes.count, 0, "시작 전에 악보가 비어야 한다")
    }

    /// 건반을 눌러 음표를 넣으면 그 음 이름과 길이로 악보에 올라간다.
    func testKeyboardAddsNotesWithChosenDuration() {
        openKeyboard()
        app.buttons["2분음표"].firstMatch.tap()
        app.buttons["C 4"].tap()
        app.buttons["E 4"].tap()
        let labels = noteLabels()
        XCTAssertEqual(labels.sorted(), ["C 4, 2분음표", "E 4, 2분음표"])
    }

    /// 검은 건반은 올림표 음으로 들어간다.
    func testBlackKeyAddsSharp() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["F 샵 4"].tap()
        XCTAssertTrue(noteLabels().contains { $0.hasPrefix("F 샵 4") || $0.hasPrefix("G 플랫 4") }, "\(noteLabels())")
    }

    /// 점음표 · 셋잇단음표 · 쉼표를 고를 수 있고 악보에 들어간다.
    func testDottedTripletAndRest() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["점음표"].firstMatch.tap()
        app.buttons["D 4"].tap()
        let afterDot = noteLabels()
        XCTAssertTrue(afterDot.contains { $0.hasPrefix("D 4") && $0.contains("점") }, "점4분음표가 들어가야 한다: \(afterDot)")
        if app.buttons["점음표"].firstMatch.isSelected { app.buttons["점음표"].firstMatch.tap() }
        app.buttons["8분음표"].firstMatch.tap()
        app.buttons["셋잇단음표"].firstMatch.tap()
        app.buttons["E 4"].tap(); app.buttons["F 4"].tap(); app.buttons["G 4"].tap()
        let afterTriplet = noteLabels()
        XCTAssertGreaterThanOrEqual(afterTriplet.filter { $0.contains("셋잇단") }.count, 3, "셋잇단 3개: \(afterTriplet)")
        let keysTop = app.buttons["쉼표, 4분음표"].frame.minY
        func scoreRests() -> Int { app.buttons.matching(NSPredicate(format: "label BEGINSWITH '쉼표, '")).allElementsBoundByIndex.filter { $0.frame.maxY < keysTop }.count }
        let before = scoreRests()
        app.buttons["쉼표, 4분음표"].tap()
        sleep(1)
        XCTAssertEqual(scoreRests(), before + 1, "쉼표가 악보에 하나 들어가야 한다")
    }

    /// 방금 넣은 음표는 한 번에 지운다.
    func testDeleteLastNote() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["D 4"].tap(); app.buttons["E 4"].tap()
        XCTAssertEqual(notes.count, 3)
        app.buttons.matching(identifier: "delete.left").firstMatch.tap()
        let labels = noteLabels()
        XCTAssertEqual(labels.count, 2)
        XCTAssertFalse(labels.contains("E 4, 4분음표"), "마지막에 넣은 E4 가 지워져야 한다: \(labels)")
    }

    /// 음표 도구를 연 채 오선을 눌러 음표를 넣는다.
    func testStaffTapAddsNote() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        let clef = app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch
        shot("notetool-open")
        let f = clef.frame
        let base = app.coordinate(withNormalizedOffset: .zero)
        let y = f.maxY - 20   // 아래쪽 줄 근처
        base.withOffset(CGVector(dx: f.maxX + 150, dy: y)).press(forDuration: 1.0)
        sleep(1)
        XCTAssertEqual(notes.count, 1, "오선을 길게 눌렀다 떼면 음표가 하나 들어가야 한다")
        XCTAssertTrue(app.buttons.matching(identifier: "chevron.down").firstMatch.exists, "음표 도구가 열린 채여야 한다")
        base.withOffset(CGVector(dx: f.maxX + 250, dy: y)).tap()
        sleep(1)
        XCTAssertEqual(notes.count, 2, "오선을 탭해도 음표가 들어가야 한다(스토어: 오선을 탭해 음표를 찍고)")
    }

    /// 음표 도구를 닫은 채 오선을 길게 눌렀다 떼면 음표가 들어간다.
    func testStaffPressWithToolClosedAddsNote() {
        let f = app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch.frame
        let base = app.coordinate(withNormalizedOffset: .zero)
        base.withOffset(CGVector(dx: f.maxX + 150, dy: f.midY)).press(forDuration: 1.0)
        sleep(1)
        XCTAssertEqual(notes.count, 1, "오선을 길게 눌렀다 떼면 음표가 하나 들어가야 한다")
        base.withOffset(CGVector(dx: f.maxX + 250, dy: f.midY + 9)).tap()
        sleep(1)
        XCTAssertEqual(notes.count, 2, "오선을 탭해도 음표가 들어가야 한다")
    }

    /// 음표 도구를 연 채 오선 가운데 줄을 길게 누르면 음표가 들어가야 한다(도구가 닫히면 안 된다).
    func testStaffMiddleLinePressAddsNote() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        let f = app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch.frame
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.maxX + 150, dy: f.midY)).press(forDuration: 1.0)
        sleep(1)
        shot("staff-middle-press")
        XCTAssertEqual(notes.count, 1, "오선 가운데 줄(B4)을 길게 눌렀는데 음표가 들어가지 않았다")
    }

    /// 음 길이 단추는 다음에 넣을 음의 길이를 고른다. 이미 넣은 음을 바꾸면 안 되는지(설계 확인용).
    func testDurationButtonDoesNotChangePreviousNote() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap()
        app.buttons["2분음표"].firstMatch.tap()
        app.buttons["E 4"].tap()
        XCTAssertEqual(noteLabels().sorted(), ["C 4, 4분음표", "E 4, 2분음표"], "앞에 넣은 음의 길이가 바뀌었다")
    }

    /// 화음: 화음을 켜고 넣으면 같은 박에 음이 쌓인다.
    func testChordStacksOnSameBeat() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        app.buttons["화음"].firstMatch.tap(); sleep(1)
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["E 4"].tap(); app.buttons["G 4"].tap()
        let xs = notes.allElementsBoundByIndex.map { Int($0.frame.midX.rounded()) }
        XCTAssertEqual(xs.count, 3, "음 3개가 있어야 한다")
        XCTAssertEqual(Set(xs).count, 1, "화음이면 세 음이 같은 가로 자리에 있어야 한다: \(xs)")
        shot("chord")
    }

    /// 여러 성부: 성부 2를 고르고 넣은 음은 성부 1과 별개로 같은 박에서 시작한다.
    func testSecondVoice() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        openKeyboard()
        app.buttons["2분음표"].firstMatch.tap()
        app.buttons["C 5"].tap()
        closeKeyboard()
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        app.buttons["성부 2"].firstMatch.tap(); sleep(1)
        app.buttons.matching(identifier: "chevron.down").firstMatch.tap(); sleep(1)
        openKeyboard()
        app.buttons["E 4"].tap()
        let all = notes.allElementsBoundByIndex
        XCTAssertEqual(all.count, 2)
        if all.count == 2 {
            XCTAssertEqual(all[0].frame.midX, all[1].frame.midX, accuracy: 6, "성부 2의 첫 음은 성부 1의 첫 음과 같은 박에 있어야 한다")
        }
        shot("voice2")
    }

    /// 재생: 누르면 정지 단추로 바뀌고, 다 연주하면 저절로 재생 단추로 돌아온다.
    func testPlaybackRunsAndEnds() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["D 4"].tap()
        closeKeyboard()
        playButton.tap()
        XCTAssertTrue(stopButton.waitForExistence(timeout: 3), "재생 중에는 정지 단추가 보여야 한다")
        // 90BPM, 카운트인 한 마디 + 두 마디 ≈ 8초
        let back = NSPredicate(format: "exists == true")
        expectation(for: back, evaluatedWith: playButton)
        waitForExpectations(timeout: 20)
        XCTAssertFalse(stopButton.exists, "연주가 끝나면 정지 단추가 사라져야 한다")
    }

    /// 재생 중 정지를 누르면 멈춘다.
    func testStopDuringPlayback() {
        openKeyboard()
        app.buttons["온음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["D 4"].tap()
        closeKeyboard()
        playButton.tap()
        XCTAssertTrue(stopButton.waitForExistence(timeout: 3))
        stopButton.tap()
        XCTAssertTrue(playButton.waitForExistence(timeout: 3), "정지를 누르면 바로 재생 단추로 돌아와야 한다")
    }

    /// 조표를 바꾸면 이름이 바뀐다.
    func testKeySignatureChanges() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["다장조"].exists)
        app.buttons["샵 쪽으로"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["G ♯1"].exists || app.staticTexts["사장조"].exists, "샵 하나 → 사장조(G)")
        app.buttons["플랫 쪽으로"].tap(); app.buttons["플랫 쪽으로"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["F ♭1"].exists || app.staticTexts["바장조"].exists, "플랫 하나 → 바장조(F)")
        app.buttons["샵 쪽으로"].tap(); sleep(1)
    }

    /// 음자리표를 낮은음자리표로 바꾼다.
    func testClefChange() {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch.tap(); sleep(1)
        app.buttons["낮은음자리표"].firstMatch.tap(); sleep(1)
        XCTAssertTrue(app.buttons["낮은음자리표"].firstMatch.exists)
        XCTAssertFalse(app.buttons["높은음자리표"].exists, "높은음자리표가 남아 있으면 안 된다")
        shot("bass-clef")
        // 원래대로
        app.buttons["낮은음자리표"].firstMatch.tap(); sleep(1)
        app.buttons["높은음자리표"].firstMatch.tap(); sleep(1)
    }

    /// 설정에서 박자표 6/8 을 고르면 악보 박자표가 6/8 로 바뀐다.
    func testTimeSignatureChange() {
        openSettings()
        let six = app.buttons["6/8"]
        scrollSettings(to: six)
        six.tap(); sleep(1)
        closeSettings()
        XCTAssertTrue(app.staticTexts["6"].exists && app.staticTexts["8"].exists, "악보에 6/8 이 보여야 한다")
        openSettings(); let four = app.buttons["4/4"]; scrollSettings(to: four); four.tap(); closeSettings()
    }

    /// 설정의 박자표 목록에 같은 박자가 두 번 나오지 않는다.
    func testTimeSignatureChoicesAreDistinct() {
        openSettings()
        scrollSettings(to: app.buttons["6/8"])
        let labels = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+/[0-9]+$")).allElementsBoundByIndex.map { $0.label }
        shot("time-signatures")
        XCTAssertEqual(labels.count, Set(labels).count, "박자표 선택지가 겹친다: \(labels)")
    }

    /// 박자표 다섯째 칸(겹쳐 보이는 '2/4')을 고르면 악보에 무엇이 그려지나 남긴다.
    func testFifthTimeSignatureChoice() {
        openSettings()
        scrollSettings(to: app.buttons["6/8"])
        let choices = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+/[0-9]+$"))
        guard choices.count >= 6 else { return XCTFail("박자표 선택지가 6개가 아니다") }
        choices.element(boundBy: 4).tap(); sleep(1)
        shot("timesig-5th")
        choices.element(boundBy: 5).tap(); sleep(1)
        shot("timesig-6th")
        let digits = app.staticTexts.matching(NSPredicate(format: "label MATCHES '^[0-9]+$'")).allElementsBoundByIndex.filter { $0.frame.minX < 200 }.map { $0.label }
        print("QAINFO timesig-6th digits=\(digits)")
        let four = app.buttons["4/4"]; four.tap()
    }

    /// 메트로놈 켜기 단추가 켜짐으로 바뀐다.
    func testMetronomeToggle() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        let m = app.buttons.matching(identifier: "metronome").firstMatch
        let before = "\(m.label)|\(m.isSelected)"
        m.tap(); sleep(1)
        let after = app.buttons.matching(identifier: "metronome").firstMatch
        let afterState = "\(after.label)|\(after.isSelected)"
        XCTAssertNotEqual(before, afterState, "메트로놈 단추를 눌러도 상태가 안 바뀐다")
        after.tap()
    }
}
