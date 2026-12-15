import XCTest

/// QA 시험 공용 도우미. 앱을 켜고, 첫 안내를 넘기고, 악보를 비우는 일을 한곳에 둔다.
class QABase: XCTestCase {
    var app: XCUIApplication!

    /// 한국어 시험에서 음표를 찾는 조건: "C 4, 4분음표", "F 샵 4, 8분음표" 같은 이름.
    static let notePredicate = NSPredicate(format: "label MATCHES %@", "^[A-G]( 샵| 플랫| 더블샵| 더블플랫)? [0-9], .*")
    var notes: XCUIElementQuery { app.buttons.matching(Self.notePredicate) }

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeRight
    }

    func launch(lang: String = "ko", locale: String = "ko_KR", skipOnboarding: Bool = true) {
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(2)
        if skipOnboarding { skipOnboardingIfShown() }
        dismissTip()
    }

    func relaunch() {
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(2)
        skipOnboardingIfShown()
        dismissTip()
    }

    func skipOnboardingIfShown() {
        // 건너뛰기는 언어마다 글이 달라 자리로 찾는다: 오른쪽 위의 첫 단추 중 도구 단추가 아닌 것.
        // 첫 안내가 떠 있으면(진행 점 "n단계 중" 이 있거나 도구 단추가 둘씩 보이면) 오른쪽 위 글 단추를 누른다.
        let ko = app.buttons["건너뛰기"]
        if ko.exists { ko.tap(); sleep(1); return }
        if app.buttons.matching(identifier: "play.fill").count > 1 {
            let top = app.buttons.allElementsBoundByIndex.filter { $0.identifier.isEmpty && $0.frame.minY < 40 && $0.frame.minX > 700 }
            top.first?.tap(); sleep(1)
        }
    }

    func dismissTip() {
        let x = app.buttons.matching(identifier: "xmark").firstMatch
        if x.exists && x.isHittable { x.tap(); sleep(1) }
    }

    var playButton: XCUIElement { app.buttons.matching(identifier: "play.fill").firstMatch }
    var stopButton: XCUIElement { app.buttons.matching(identifier: "stop.fill").firstMatch }

    func openKeyboard() {
        let k = app.buttons.matching(identifier: "pianokeys").firstMatch
        if !k.isSelected { k.tap(); sleep(1) }
    }

    func closeKeyboard() {
        let k = app.buttons.matching(identifier: "pianokeys").firstMatch
        if k.isSelected { k.tap(); sleep(1) }
    }

    /// 건반의 '마지막 음 지우기' 로 악보를 다 비운다(앞 시험의 자료에 기대지 않으려고).
    func clearScore() {
        openKeyboard()
        let del = app.buttons.matching(identifier: "delete.left").firstMatch
        var n = 0
        while del.exists && del.isEnabled && n < 80 { del.tap(); n += 1 }
        closeKeyboard()
    }

    func openSettings() {
        app.buttons.matching(identifier: "slider.horizontal.3").firstMatch.tap(); sleep(1)
    }

    func closeSettings() {
        let x = app.buttons.matching(identifier: "xmark.circle.fill").firstMatch
        if x.exists { x.tap(); sleep(1) }
    }

    /// 설정 칸을 위로 밀어 element 가 보이게 한다.
    func scrollSettings(to element: XCUIElement, maxSwipes: Int = 6) {
        var i = 0
        while !(element.exists && element.isHittable) && i < maxSwipes {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.3)))
            sleep(1); i += 1
        }
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.lifetime = .keepAlways; a.name = name; add(a)
    }

    func noteLabels() -> [String] { notes.allElementsBoundByIndex.map { $0.label } }

    override func tearDown() {
        if let app, (testRun?.totalFailureCount ?? 0) > 0 {
            shot("fail-\(name)")
            let t = XCTAttachment(string: app.debugDescription); t.lifetime = .keepAlways; t.name = "tree-\(name)"; add(t)
        }
        super.tearDown()
    }
}
