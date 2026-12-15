import XCTest

/// 처음 설치한 뒤의 첫 안내. 이 시험은 앱을 막 지운 뒤 맨 먼저 돌아야 의미가 있다(이름 앞 'QAA' 로 맨 앞에 둔다).
final class QAAOnboardingTests: QABase {

    func testOnboardingWalkthrough() throws {
        launch(skipOnboarding: false)
        let step1 = app.otherElements["3단계 중 1단계"]
        guard step1.exists else { throw XCTSkip("첫 안내가 이미 지나갔다(앱을 지우고 다시 돌릴 것)") }
        shot("onboarding-1")
        let next = app.buttons["다음"]
        XCTAssertFalse(next.isEnabled, "1단계에서는 재생하기 전 '다음' 이 꺼져 있다")
        let plays = app.buttons.matching(identifier: "play.fill")
        plays.element(boundBy: plays.count - 1).tap()
        sleep(2)
        shot("onboarding-after-play")
        XCTAssertTrue(app.buttons["건너뛰기"].exists || next.exists, "1단계에서 재생을 누르자 2·3단계를 보여 주지 않고 첫 안내가 통째로 사라졌다")
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: next)
        waitForExpectations(timeout: 15)
        next.tap(); sleep(1)
        XCTAssertTrue(app.otherElements["3단계 중 2단계"].exists, "다음을 누르면 2단계로 가야 한다")
        shot("onboarding-2")
    }
}
