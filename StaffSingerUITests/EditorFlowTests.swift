import XCTest

/// 한 번 깨졌던 흐름: 설정의 Pro 줄이 요금제를 열고, 음표 도구를 연 채 오선에 음을 넣을 수 있다.
final class EditorFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeRight
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-hasSeenOnboarding", "YES"]
        app.launch()
        // 켤 때 뜨는 Siri 안내가 있으면 닫는다
        let tip = app.buttons.matching(identifier: "xmark").firstMatch
        if tip.waitForExistence(timeout: 3), tip.isHittable { tip.tap() }
    }

    func testProRowOpensPaywall() {
        app.buttons["설정"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '초견 Pro'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["나중에"].waitForExistence(timeout: 5), "Pro 줄을 눌렀는데 요금제가 안 열린다")
    }

    func testStaffTakesNotesWhileNoteToolsAreOpen() {
        let notes = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^[A-G]( 샵| 플랫)? [0-9], .*"))
        app.buttons["건반"].tap()
        let delete = app.buttons["마지막 음 지우기"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        while delete.isEnabled { delete.tap() }
        app.buttons["건반"].tap()

        app.buttons["음표 도구"].tap()
        XCTAssertTrue(app.buttons["쉼표 모드"].waitForExistence(timeout: 5))
        sleep(1)
        let clef = app.buttons.matching(NSPredicate(format: "label ENDSWITH '음자리표'")).firstMatch.frame
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: clef.maxX + 150, dy: clef.midY)).press(forDuration: 0.8)
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 3), "오선을 눌렀는데 음이 안 들어간다")
        XCTAssertTrue(app.buttons["쉼표 모드"].exists, "음을 넣었는데 음표 도구가 닫혔다")
    }

    /// 첫 안내: 재생을 눌러도 안내가 닫히지 않고 1 → 2 → 3단계로 이어진다.
    func testOnboardingGoesThroughAllSteps() {
        // 안내는 빈 악보에서만 1단계부터 시작한다
        app.buttons["건반"].tap()
        let delete = app.buttons["마지막 음 지우기"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        while delete.isEnabled { delete.tap() }
        app.terminate()
        app.launchArguments += ["-ForceOnboarding"]
        app.launch()

        XCTAssertTrue(app.otherElements["3단계 중 1단계"].waitForExistence(timeout: 10))
        let next = app.buttons["다음"]
        XCTAssertFalse(next.isEnabled, "들어 보기 전에는 '다음' 이 꺼져 있다")
        // 안내 뒤에 깔린 편집 화면에도 재생 단추가 있다. 안내 것은 화면 가운데 아래쪽이다
        let play = app.buttons.matching(identifier: "play.fill").allElementsBoundByIndex
            .max { $0.frame.midY < $1.frame.midY }
        play?.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: next)
        waitForExpectations(timeout: 10)
        next.tap()
        XCTAssertTrue(app.otherElements["3단계 중 2단계"].waitForExistence(timeout: 5), "다음을 눌렀는데 2단계가 아니다")
        // 뒤에 깔린 악보의 음자리표도 같은 이름이다. 안내 것이 훨씬 넓다
        let clef = app.buttons.matching(identifier: "높은음자리표").allElementsBoundByIndex
            .max { $0.frame.width < $1.frame.width }
        clef?.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.otherElements["3단계 중 3단계"].waitForExistence(timeout: 5), "음자리표를 골랐는데 3단계가 아니다")
    }

    /// 방금 넣은 음은 다음 길이를 골라도 그대로, 직접 눌러 고른 음은 바뀐다. 조표는 이름으로 나온다.
    func testLengthButtonsLeaveTheLastNoteAlone() {
        app.buttons["건반"].tap()
        let delete = app.buttons["마지막 음 지우기"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        while delete.isEnabled { delete.tap() }

        app.buttons["4분음표"].firstMatch.tap()
        app.buttons["C 4"].tap()
        app.buttons["2분음표"].firstMatch.tap()
        let placed = app.buttons["C 4, 4분음표"]
        XCTAssertTrue(placed.waitForExistence(timeout: 3), "길이를 골랐더니 방금 넣은 음까지 바뀌었다")
        app.buttons["E 4"].tap()
        XCTAssertTrue(app.buttons["E 4, 2분음표"].waitForExistence(timeout: 3))

        placed.tap()
        app.buttons["8분음표"].firstMatch.tap()
        XCTAssertTrue(app.buttons["C 4, 8분음표"].waitForExistence(timeout: 3), "직접 고른 음의 길이가 안 바뀐다")
    }
}
