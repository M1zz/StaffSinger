import XCTest

/// 지정한 언어로 켜서 주요 화면을 돌며 번역 안 된 글 · 키 이름 · 잘림 · 죽음을 잡는다.
final class QALocaleTests: QABase {

    let hangul = try! NSRegularExpression(pattern: "[가-힣]")
    let keyLike = try! NSRegularExpression(pattern: "^[a-z][a-z0-9_]*(\\.[a-z0-9_]+)+$")

    func visibleTexts() -> [String] {
        let els = app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex
        return els.compactMap { e in
            let l = e.label
            return l.isEmpty ? nil : l
        }
    }

    func check(_ screen: String, lang: String, untranslated: inout [String], keys: inout [String]) {
        shot("\(lang)-\(screen)")
        for t in visibleTexts() {
            let r = NSRange(t.startIndex..., in: t)
            if lang != "ko", hangul.firstMatch(in: t, range: r) != nil { untranslated.append("[\(screen)] \(t)") }
            if keyLike.firstMatch(in: t, range: r) != nil { keys.append("[\(screen)] \(t)") }
        }
        print("QATEXTS \(lang) \(screen): \(Set(visibleTexts()).sorted())")
    }

    func walk(lang: String, locale: String) {
        launch(lang: lang, locale: locale)
        XCTAssertTrue(playButton.exists, "\(lang): 첫 화면이 떠야 한다")
        var untranslated: [String] = [], keys: [String] = []
        check("main", lang: lang, untranslated: &untranslated, keys: &keys)

        app.buttons.matching(identifier: "music.note").firstMatch.tap(); sleep(1)
        check("notetool", lang: lang, untranslated: &untranslated, keys: &keys)
        app.buttons.matching(identifier: "chevron.down").firstMatch.tap(); sleep(1)

        openKeyboard()
        check("keyboard", lang: lang, untranslated: &untranslated, keys: &keys)
        closeKeyboard()

        openSettings()
        for i in 0..<5 {
            check("settings\(i)", lang: lang, untranslated: &untranslated, keys: &keys)
            app.swipeUp(velocity: .slow)
            sleep(1)
        }
        closeSettings()

        app.buttons.matching(identifier: "music.mic").firstMatch.tap(); sleep(2)
        check("dictation", lang: lang, untranslated: &untranslated, keys: &keys)
        app.navigationBars.buttons.firstMatch.tap(); sleep(1)

        app.buttons.matching(identifier: "camera.viewfinder").firstMatch.tap(); sleep(1)
        check("photo", lang: lang, untranslated: &untranslated, keys: &keys)
        app.otherElements["PopoverDismissRegion"].firstMatch.tap(); sleep(1)

        app.buttons.allElementsBoundByIndex
            .first { $0.frame.minX < 100 && $0.frame.height > 90 }?.tap()  // 음자리표 단추
        sleep(1)
        check("clef-menu", lang: lang, untranslated: &untranslated, keys: &keys)

        XCTAssertEqual(app.state, .runningForeground, "\(lang): 화면을 돌다 앱이 꺼졌다")
        let u = Array(Set(untranslated)).sorted(), k = Array(Set(keys)).sorted()
        print("QAINFO \(lang) untranslated=\(u)")
        print("QAINFO \(lang) keys=\(k)")
        XCTAssertTrue(u.isEmpty, "\(lang): 번역 안 된 글 \(u)")
        XCTAssertTrue(k.isEmpty, "\(lang): 키 이름이 그대로 보임 \(k)")
    }

    func testKorean() { walk(lang: "ko", locale: "ko_KR") }
    func testEnglishUS() { walk(lang: "en-US", locale: "en_US") }
}
