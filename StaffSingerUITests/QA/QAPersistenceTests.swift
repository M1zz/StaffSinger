import XCTest

/// 만든 것 · 고친 것 · 지운 것 · 설정이 앱을 강제로 끄고 다시 켠 뒤에도 남는가.
final class QAPersistenceTests: QABase {

    override func setUp() {
        super.setUp()
        launch()
        clearScore()
    }

    func testNotesSurviveRelaunch() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["A 4"].tap()
        app.buttons["8분음표"].firstMatch.tap(); app.buttons["D 5"].tap()
        let before = noteLabels().sorted()
        XCTAssertEqual(before.count, 3)
        relaunch()
        let after = noteLabels().sorted()
        XCTAssertEqual(after, before, "다시 켠 악보에 적은 음표가 그대로 있어야 한다")
    }

    /// 사용자가 홈으로 나갔다가(앱 전환기에서) 끄는 흐름에서도 남는가.
    func testNotesSurviveBackgroundThenKill() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["G 4"].tap()
        let before = noteLabels().sorted()
        XCUIDevice.shared.press(.home)
        sleep(3)
        relaunch()
        XCTAssertEqual(noteLabels().sorted(), before, "홈으로 나갔다 끈 뒤 다시 켜니 악보가 비었다")
    }

    /// 언어 인자 없이 평범하게 다시 켜도 같은가(시험용 실행 인자 탓이 아닌지 가른다).
    func testNotesSurvivePlainRelaunch() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["E 4"].tap()
        app.terminate()
        let plain = XCUIApplication()
        plain.launch(); sleep(3)
        app = plain
        skipOnboardingIfShown(); dismissTip()
        XCTAssertEqual(noteLabels(), ["E 4, 4분음표"], "평범하게 다시 켜도 악보가 비었다")
    }

    func testDeletionSurvivesRelaunch() {
        openKeyboard()
        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap(); app.buttons["D 4"].tap()
        app.buttons.matching(identifier: "delete.left").firstMatch.tap()
        relaunch()
        XCTAssertEqual(noteLabels(), ["C 4, 4분음표"], "지운 음은 다시 켜도 없어야 한다")
    }

    func testTempoSurvivesRelaunch() {
        openSettings()
        let slider = app.sliders.firstMatch
        scrollSettings(to: slider)
        slider.adjust(toNormalizedSliderPosition: 0.8); sleep(1)
        let bpm = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' BPM'")).firstMatch.label
        XCTAssertNotEqual(bpm, "90 BPM", "슬라이더로 템포가 바뀌어야 한다")
        closeSettings()
        relaunch()
        openSettings()
        let slider2 = app.sliders.firstMatch
        scrollSettings(to: slider2)
        let bpm2 = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ' BPM'")).firstMatch.label
        XCTAssertEqual(bpm2, bpm, "다시 켜도 템포가 남아야 한다")
        slider2.adjust(toNormalizedSliderPosition: 0.3)
    }

    func testTitleSurvivesRelaunch() {
        openSettings()
        let field = app.textFields.firstMatch
        scrollSettings(to: field)
        field.tap()
        if let v = field.value as? String, !v.isEmpty {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: v.count + 2))
        }
        field.typeText("큐에이 연습곡\n"); sleep(1)
        closeSettings()
        relaunch()
        openSettings()
        let f2 = app.textFields.firstMatch
        scrollSettings(to: f2)
        XCTAssertEqual(f2.value as? String, "큐에이 연습곡", "악보 제목이 다시 켠 뒤에도 남아야 한다")
    }

    func testClefAndKeySurviveRelaunch() {
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        app.buttons["샵 쪽으로"].tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["사장조"].exists)
        app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch.tap(); sleep(1)
        app.buttons["가온음자리표"].firstMatch.tap(); sleep(1)
        relaunch()
        XCTAssertTrue(app.buttons["가온음자리표"].firstMatch.exists, "음자리표가 다시 켠 뒤에도 남아야 한다")
        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        XCTAssertTrue(app.staticTexts["사장조"].exists, "조표가 다시 켠 뒤에도 남아야 한다")
        // 원래대로
        app.buttons["플랫 쪽으로"].tap()
        app.buttons["가온음자리표"].firstMatch.tap(); sleep(1); app.buttons["높은음자리표"].firstMatch.tap()
    }
}
