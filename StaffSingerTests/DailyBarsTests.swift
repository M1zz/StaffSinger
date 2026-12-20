//
//  DailyBarsTests.swift
//  StaffSingerTests
//
//  홈 화면 위젯의 오늘의 두 마디 (→ Models/DailyBars.swift).
//

import XCTest
@testable import StaffSinger

final class DailyBarsTests: XCTestCase {

    /// 어느 날이든 두 마디가 꽉 차고, 부르기 쉬운 자리 안에서 3도보다 멀리 뛰지 않는다(끝 음만 빼고).
    func testEveryDayIsTwoSingableBars() {
        for day in 739_000..<739_800 {
            let notes = DailyBars(day: day).notes
            XCTAssertEqual(notes.map(\.length).reduce(0, +), 8)
            XCTAssertTrue(notes.contains { $0.beat == 4 }, "마디 줄을 넘는 음이 있다")
            XCTAssertTrue(notes.allSatisfy { (0...8).contains($0.step) })
            for (a, b) in zip(notes, notes.dropFirst().dropLast()) { XCTAssertLessThanOrEqual(abs(a.step - b.step), 2) }
        }
    }

    func testSameDaySameBarsAndDaysDiffer() {
        let midnight = Calendar.current.startOfDay(for: .now)
        XCTAssertEqual(DailyBars.on(midnight), DailyBars.on(midnight.addingTimeInterval(3600 * 20)))
        XCTAssertGreaterThan(Set((0..<30).map { DailyBars(day: 739_000 + $0).notes.map(\.step) }).count, 25)
    }

    func testScorePlaysTheSameNotes() {
        let bars = DailyBars(day: 739_000)
        XCTAssertEqual(bars.score.totalBeats, 8)
        XCTAssertEqual(bars.score.notes.map(\.pitch.midi), bars.notes.map(\.midi))
        XCTAssertEqual(DailyBars.Note(step: 7, beat: 0, length: 1).midi, 72)
    }
}
