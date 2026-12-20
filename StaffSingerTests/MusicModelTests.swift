//
//  MusicModelTests.swift
//  StaffSingerTests
//
//  Unit tests for the music model: durations (incl. dotted), measure capacity
//  (catching the "5 beats in a 4/4 bar" / barline-crossing bugs), chord
//  grouping, key signatures, pitch spelling, and the staff-layout round trip.
//

import XCTest
import UIKit
@testable import StaffSinger

final class MusicModelTests: XCTestCase {

    // MARK: - Helpers

    /// Build a melody (one note per beat slot) from (duration, dotted) pairs,
    /// laying each note right after the previous one — exactly how the editor
    /// appends notes.
    private func melody(_ items: [(NoteDuration, Bool)],
                        beats: Int = 4, unit: Int = 4) -> Score {
        var score = Score()
        score.beatsPerMeasure = beats
        score.beatUnit = unit
        var cursor = 0.0
        for (dur, dotted) in items {
            let n = ScoreNote(pitch: .middleC, duration: dur,
                              beatOffset: cursor, dotted: dotted)
            score.notes.append(n)
            cursor += n.beats
        }
        return score
    }

    private func note(_ dur: NoteDuration, at beat: Double,
                      dotted: Bool = false, midi: Int = 60) -> ScoreNote {
        ScoreNote(pitch: Pitch(midi: midi), duration: dur,
                  beatOffset: beat, dotted: dotted)
    }

    // MARK: - Durations

    func testDurationBeats() {
        XCTAssertEqual(NoteDuration.whole.beats, 4.0)
        XCTAssertEqual(NoteDuration.half.beats, 2.0)
        XCTAssertEqual(NoteDuration.quarter.beats, 1.0)
        XCTAssertEqual(NoteDuration.eighth.beats, 0.5)
        XCTAssertEqual(NoteDuration.sixteenth.beats, 0.25)
    }

    func testDottedNoteBeats() {
        XCTAssertEqual(note(.quarter, at: 0, dotted: true).beats, 1.5, accuracy: 1e-9,
                       "점4분음표는 1.5박이어야 한다")
        XCTAssertEqual(note(.half, at: 0, dotted: true).beats, 3.0, accuracy: 1e-9)
        XCTAssertEqual(note(.eighth, at: 0, dotted: true).beats, 0.75, accuracy: 1e-9)
        XCTAssertEqual(note(.quarter, at: 0, dotted: false).beats, 1.0)
    }

    func testDurationLabel() {
        // 이름은 기기 언어로 나온다 — 한국어 글자에 못박으면 영어 기기에서 깨진다("Quarter note").
        let quarter = note(.quarter, at: 0).duration.displayName
        XCTAssertEqual(note(.quarter, at: 0).durationLabel, quarter)
        XCTAssertEqual(note(.quarter, at: 0, dotted: true).durationLabel, String(localized: "점\(quarter)", bundle: .main))
        if Locale.preferredLanguages.first?.hasPrefix("ko") == true {
            XCTAssertEqual(note(.quarter, at: 0).durationLabel, "4분음표")
            XCTAssertEqual(note(.quarter, at: 0, dotted: true).durationLabel, "점4분음표")
        }
    }

    func testTripletBeats() {
        // Three eighth-triplets fill one quarter beat (each = 1/3 beat).
        var n = note(.eighth, at: 0); n.triplet = true
        XCTAssertEqual(n.beats, 1.0 / 3.0, accuracy: 1e-9, "셋잇단 8분음표는 1/3박")
        XCTAssertEqual(n.durationLabel, String(localized: "셋잇단\(n.duration.displayName)", bundle: .main))
        if Locale.preferredLanguages.first?.hasPrefix("ko") == true {
            XCTAssertEqual(n.durationLabel, "셋잇단8분음표")
        }

        // Three quarter-triplets fill two beats (each = 2/3 beat).
        var q = note(.quarter, at: 0); q.triplet = true
        XCTAssertEqual(q.beats, 2.0 / 3.0, accuracy: 1e-9)
        XCTAssertEqual(q.beats * 3, 2.0, accuracy: 1e-9, "셋잇단 4분음표 셋 = 2박")
    }

    func testTripletThreeEighthsFillABeat() {
        // Three eighth-triplets tile beats 0, 1/3, 2/3 — exactly one quarter beat.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        var beat = 0.0
        for _ in 0..<3 {
            var n = note(.eighth, at: beat); n.triplet = true
            s.notes.append(n); beat += n.beats
        }
        XCTAssertEqual(s.totalBeats, 1.0, accuracy: 1e-9, "셋잇단 8분음표 셋은 한 박")
    }

    func testTotalBeats() {
        let score = melody([(.quarter, false), (.half, false), (.quarter, true)])
        // 1.0 + 2.0 + 1.5 = 4.5
        XCTAssertEqual(score.totalBeats, 4.5, accuracy: 1e-9)
    }

    // MARK: - Time signature

    func testQuarterBeatsPerMeasure() {
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        XCTAssertEqual(s.measureCapacity, 4.0)
        s.beatsPerMeasure = 6; s.beatUnit = 8
        XCTAssertEqual(s.measureCapacity, 3.0, accuracy: 1e-9, "6/8 = 3 quarter beats")
        s.beatsPerMeasure = 3; s.beatUnit = 4
        XCTAssertEqual(s.measureCapacity, 3.0)
    }

    // MARK: - Measure validation (the bugs the user cares about)

    func testFullBarIsWellFormed() {
        let s = melody([(.quarter, false), (.quarter, false),
                        (.quarter, false), (.quarter, false)])
        XCTAssertEqual(s.measureLoads()[0], 4.0)
        XCTAssertTrue(s.overfilledMeasures.isEmpty)
        XCTAssertTrue(s.barlineCrossings.isEmpty)
        XCTAssertTrue(s.isWellFormed)
    }

    func testFiveQuartersSpanTwoBars() {
        // Five quarter notes are NOT five-in-one-bar: they tile into two bars.
        let s = melody(Array(repeating: (.quarter, false), count: 5))
        XCTAssertEqual(s.measureLoads()[0], 4.0)
        XCTAssertEqual(s.measureLoads()[1], 1.0)
        XCTAssertTrue(s.overfilledMeasures.isEmpty)
    }

    func testOverfilledMeasureDetected() {
        // Quarter, quarter, quarter at 0,1,2 then a HALF at beat 3 → the bar
        // holds 1+1+1+2 = 5 beats and the half spills past the barline.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        s.notes = [note(.quarter, at: 0), note(.quarter, at: 1),
                   note(.quarter, at: 2), note(.half, at: 3)]
        XCTAssertEqual(s.measureLoads()[0] ?? .nan, 5.0, accuracy: 1e-9, "한 마디에 5박")
        XCTAssertEqual(s.overfilledMeasures, [0])
        XCTAssertEqual(s.barlineCrossings, [3.0])
        XCTAssertFalse(s.isWellFormed)
    }

    func testDottedOverfill() {
        // 4/4 bar: half (2) + dotted half (3) starting at beat 2 → 5 beats,
        // and the dotted half crosses the barline.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        s.notes = [note(.half, at: 0), note(.half, at: 2, dotted: true)]
        XCTAssertEqual(s.measureLoads()[0] ?? .nan, 5.0, accuracy: 1e-9)
        XCTAssertEqual(s.overfilledMeasures, [0])
        XCTAssertEqual(s.barlineCrossings, [2.0])
    }

    func testChordCountsOnce() {
        // A chord (three notes sharing beat 0) plus three more quarters fills
        // the bar exactly — the chord must not be counted three times.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        s.notes = [note(.quarter, at: 0, midi: 60),
                   note(.quarter, at: 0, midi: 64),
                   note(.quarter, at: 0, midi: 67),
                   note(.quarter, at: 1), note(.quarter, at: 2), note(.quarter, at: 3)]
        XCTAssertEqual(s.measureLoads()[0] ?? .nan, 4.0, accuracy: 1e-9)
        XCTAssertTrue(s.isWellFormed)
    }

    func testThreeFourOverfill() {
        // 3/4 bar holds 3 beats; four quarters at 0,1,2 plus one more at 3 are
        // two bars, but a whole note (4) in a 3/4 bar overfills + crosses.
        var s = Score(); s.beatsPerMeasure = 3; s.beatUnit = 4
        s.notes = [note(.whole, at: 0)]
        XCTAssertEqual(s.measureLoads()[0], 4.0)
        XCTAssertEqual(s.overfilledMeasures, [0])
        XCTAssertEqual(s.barlineCrossings, [0.0])
    }

    func testEmptyScoreWellFormed() {
        XCTAssertTrue(Score().isWellFormed)
        XCTAssertTrue(Score().overfilledMeasures.isEmpty)
    }

    func testTwoVoicesFullBarNotOverfilled() {
        // Each voice independently fills the 4/4 bar — together that's harmony,
        // not an overfilled measure.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        for b in 0..<4 { s.notes.append(note(.quarter, at: Double(b))) }            // layer 0
        for b in 0..<4 {
            var n = note(.quarter, at: Double(b)); n.layer = 1; s.notes.append(n)   // layer 1
        }
        XCTAssertEqual(s.measureLoads()[0] ?? .nan, 4.0, accuracy: 1e-9,
                       "마디 부하는 가장 무거운 성부 기준")
        XCTAssertTrue(s.overfilledMeasures.isEmpty, "두 성부가 각각 한 마디면 초과 아님")
    }

    func testOverfillInSecondVoiceIsCaught() {
        // Layer 0 is fine; layer 1 packs 5 beats into a 4/4 bar → caught.
        var s = Score(); s.beatsPerMeasure = 4; s.beatUnit = 4
        s.notes = [note(.quarter, at: 0)]   // layer 0
        for spec: (NoteDuration, Double) in [(.half, 0), (.half, 2), (.quarter, 3)] {
            var n = note(spec.0, at: spec.1); n.layer = 1; s.notes.append(n)
        }
        XCTAssertEqual(s.measureLoads()[0] ?? .nan, 5.0, accuracy: 1e-9)
        XCTAssertEqual(s.overfilledMeasures, [0])
    }

    // MARK: - Chord grouping

    func testChordGroupsSortedAndGrouped() {
        var s = Score()
        s.notes = [note(.quarter, at: 2), note(.quarter, at: 0, midi: 60),
                   note(.quarter, at: 0, midi: 64)]
        let groups = s.chordGroups
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups[0].beat, 0.0)
        XCTAssertEqual(groups[0].notes.count, 2)
        XCTAssertEqual(groups[1].beat, 2.0)
    }

    // MARK: - Key signatures

    func testKeySignatureSharps() {
        // D major = 2 sharps: F♯, C♯ (letters F=3, C=0).
        let d = KeySignature(count: 2)
        XCTAssertEqual(d.alteration(forLetter: 3), 1, "F는 샵")
        XCTAssertEqual(d.alteration(forLetter: 0), 1, "C는 샵")
        XCTAssertEqual(d.alteration(forLetter: 4), 0, "G는 그대로")
    }

    func testKeySignatureFlats() {
        // B♭ major = 2 flats: B♭, E♭ (letters B=6, E=2).
        let bflat = KeySignature(count: -2)
        XCTAssertEqual(bflat.alteration(forLetter: 6), -1, "B는 플랫")
        XCTAssertEqual(bflat.alteration(forLetter: 2), -1, "E는 플랫")
        XCTAssertEqual(bflat.alteration(forLetter: 5), 0, "A는 그대로")
    }

    func testKeySignatureCMajor() {
        let c = KeySignature(count: 0)
        for letter in 0...6 {
            XCTAssertEqual(c.alteration(forLetter: letter), 0)
        }
    }

    func testKeySignatureShortLabel() {
        // 이름은 열다섯 조 모두 "사장조" 한 가지 꼴이고, 조마다 다르다.
        let names = (-7...7).map { KeySignature(count: $0).name }
        XCTAssertEqual(Set(names).count, 15)
        if Bundle.main.preferredLocalizations.first == "ko" {
            XCTAssertTrue(names.allSatisfy { $0.hasSuffix("장조") })
            XCTAssertEqual([0, 1, -1, -2].map { KeySignature(count: $0).name }, ["다장조", "사장조", "바장조", "내림나장조"])
        }
        XCTAssertEqual(KeySignature(count: 0).shortLabel, "")
        XCTAssertEqual(KeySignature(count: 3).shortLabel, "♯3")
        XCTAssertEqual(KeySignature(count: -4).shortLabel, "♭4")
    }

    // MARK: - Pitch spelling

    func testPitchNames() {
        XCTAssertEqual(Pitch(midi: 60).name, "C")
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: false).name, "C#")
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: true).name, "Db")
        XCTAssertEqual(Pitch(midi: 70, prefersFlat: true).name, "Bb")
        XCTAssertEqual(Pitch(midi: 60).octave, 4, "Middle C = octave 4")
    }

    func testPitchLetterAndAlteration() {
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: false).letterIndex, 0, "C# is letter C")
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: false).alteration, 1)
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: true).letterIndex, 1, "Db is letter D")
        XCTAssertEqual(Pitch(midi: 61, prefersFlat: true).alteration, -1)
        XCTAssertEqual(Pitch(midi: 60).alteration, 0)
    }

    func testMidiClamping() {
        XCTAssertEqual(Pitch(midi: -5).midi, 0)
        XCTAssertEqual(Pitch(midi: 999).midi, 127)
    }

    // MARK: - Staff layout

    func testStaffLayoutPitchRoundTrip() {
        let layout = StaffLayout(lineSpacing: 18, topLineY: 100)
        // Every natural pitch in a sensible range must map to a Y and back.
        for midi in stride(from: 60, through: 81, by: 1) {
            let p = Pitch(midi: midi)
            guard !p.isAccidental else { continue }   // only naturals land on lines
            let y = layout.y(for: p)
            let back = layout.pitch(forY: y)
            XCTAssertEqual(back.midi, midi, "Y \(y) should map back to MIDI \(midi)")
        }
    }

    func testTopLineIsF5() {
        let layout = StaffLayout(lineSpacing: 18, topLineY: 100)
        // The top staff line is F5 (MIDI 77) on a treble staff.
        XCTAssertEqual(layout.y(for: Pitch(midi: 77)), 100, accuracy: 0.001)
    }

    // MARK: - Clefs

    func testClefTopLinePitch() {
        // The top staff line lands on the clef's reference pitch.
        let s: CGFloat = 18, top: CGFloat = 100
        XCTAssertEqual(StaffLayout(lineSpacing: s, topLineY: top, clef: .treble)
                        .y(for: Pitch(midi: 77)), top, accuracy: 0.001, "높은음자리표 윗줄 = F5")
        XCTAssertEqual(StaffLayout(lineSpacing: s, topLineY: top, clef: .alto)
                        .y(for: Pitch(midi: 67)), top, accuracy: 0.001, "가온음자리표 윗줄 = G4")
        XCTAssertEqual(StaffLayout(lineSpacing: s, topLineY: top, clef: .bass)
                        .y(for: Pitch(midi: 57)), top, accuracy: 0.001, "낮은음자리표 윗줄 = A3")
    }

    func testAltoClefMiddleLineIsMiddleC() {
        // The 가온음자리표 (alto) centers middle C (MIDI 60) on the middle line.
        let s: CGFloat = 18, top: CGFloat = 100
        let layout = StaffLayout(lineSpacing: s, topLineY: top, clef: .alto)
        XCTAssertEqual(layout.y(for: Pitch(midi: 60)), top + 2 * s, accuracy: 0.001)
    }

    func testBassClefMiddleLineIsD3() {
        // The 낮은음자리표 (bass) middle line is D3 (MIDI 50).
        let s: CGFloat = 18, top: CGFloat = 100
        let layout = StaffLayout(lineSpacing: s, topLineY: top, clef: .bass)
        XCTAssertEqual(layout.y(for: Pitch(midi: 50)), top + 2 * s, accuracy: 0.001)
    }

    func testClefRoundTripsAcrossClefs() {
        // Every natural pitch on each clef's staff maps to a Y and back.
        let ranges: [(Clef, ClosedRange<Int>)] = [
            (.treble, 64...77),   // E4…F5
            (.alto, 53...67),     // F3…G4
            (.bass, 45...57),     // A2…A3
        ]
        for (clef, range) in ranges {
            let layout = StaffLayout(lineSpacing: 18, topLineY: 100, clef: clef)
            for midi in range {
                let p = Pitch(midi: midi)
                guard !p.isAccidental else { continue }
                XCTAssertEqual(layout.pitch(forY: layout.y(for: p)).midi, midi,
                               "\(clef) MIDI \(midi) round-trip")
            }
        }
    }

    func testClefMiddleLineMidi() {
        XCTAssertEqual(Clef.treble.middleLineMidi, 71)   // B4
        XCTAssertEqual(Clef.alto.middleLineMidi, 60)     // C4
        XCTAssertEqual(Clef.bass.middleLineMidi, 50)     // D3
    }
}

// MARK: - Editor behavior (bar-aware note placement)

@MainActor
final class EditorBehaviorTests: XCTestCase {

    /// The editor now persists the last duration & dot to UserDefaults, so each
    /// test must start from a clean slate or earlier tests leak state into later
    /// ones (and across runs).
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: "editor.selectedDuration")
        UserDefaults.standard.removeObject(forKey: "editor.selectedDotted")
    }

    private func makeVM() -> ScoreViewModel {
        ScoreViewModel(audio: AudioEngine())
    }

    /// 길이 단추는 직접 고른 음만 바꾼다. 방금 넣었을 뿐인 음은 그대로 — 다음에 넣을 음의 길이만 바뀐다.
    @MainActor
    func testLengthChangesOnlyAPickedNote() {
        let vm = ScoreViewModel(audio: AudioEngine())
        vm.selectedDuration = .quarter; vm.selectedDotted = false
        vm.addNote(pitch: .middleC)
        XCTAssertNotNil(vm.selectedNoteID)
        XCTAssertNil(vm.pickedNoteID, "방금 넣은 음은 고른 음이 아니다")

        vm.pick(vm.score.notes[0].id)
        XCTAssertEqual(vm.pickedNoteID, vm.score.notes[0].id)

        vm.dropCursor()
        XCTAssertNil(vm.pickedNoteID, "고르기를 마치면 다시 다음 음의 길이만 바뀐다")
    }

    /// A score and its settings come back after the app is closed and reopened.
    func testScoreSurvivesReopening() {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID())/score.json")
        let vm = ScoreViewModel(audio: AudioEngine(), file: file)
        vm.addNote(pitch: Pitch(midi: 60))
        vm.addNote(pitch: Pitch(midi: 64))
        vm.deleteLast()
        vm.addNote(pitch: Pitch(midi: 66))
        vm.setTempo(179)
        vm.setTimeSignature(beats: 6, unit: 8)
        vm.setKeySignature(1)
        vm.score.clef = .alto
        vm.score.title = "연습곡"

        let reopened = ScoreViewModel(audio: AudioEngine(), file: file)
        XCTAssertEqual(reopened.score, vm.score)
        XCTAssertEqual(reopened.score.notes.map(\.pitch.midi), [60, 66])
    }

    /// The onboarding's example tune never becomes the person's own score.
    func testOnboardingSampleIsNotKept() {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID())/score.json")
        let vm = ScoreViewModel(audio: AudioEngine(), file: file)
        vm.showSample([ScoreNote(pitch: .middleC, duration: .quarter, beatOffset: 0)])
        XCTAssertEqual(vm.score.notes.count, 1)
        XCTAssertTrue(ScoreViewModel(audio: AudioEngine(), file: file).score.notes.isEmpty)
        vm.removeSample()
        XCTAssertTrue(vm.score.notes.isEmpty)
    }

    /// Every time signature on offer is a different one.
    func testTimeSignatureChoicesAreDistinct() {
        XCTAssertEqual(Set(Score.timeSignatures).count, Score.timeSignatures.count)
    }

    /// The last-chosen duration & dot should carry over to a freshly created
    /// editor (i.e. persist across launches), not reset to a quarter note.
    func testSelectedDurationPersistsAcrossInstances() {
        let defaults = UserDefaults.standard
        let durKey = "editor.selectedDuration", dotKey = "editor.selectedDotted"
        let savedDur = defaults.string(forKey: durKey)
        let savedDot = defaults.object(forKey: dotKey)
        defer {
            if let savedDur { defaults.set(savedDur, forKey: durKey) } else { defaults.removeObject(forKey: durKey) }
            if let savedDot { defaults.set(savedDot, forKey: dotKey) } else { defaults.removeObject(forKey: dotKey) }
        }

        let vm1 = makeVM()
        vm1.selectedDuration = .eighth
        vm1.selectedDotted = true

        let vm2 = makeVM()   // simulates a relaunch
        XCTAssertEqual(vm2.selectedDuration, .eighth, "마지막 음표 길이가 기본값으로 유지돼야 한다")
        XCTAssertTrue(vm2.selectedDotted, "마지막 점음표 설정도 유지돼야 한다")
    }

    /// A rest of the current duration can be inserted (rest-mode placement
    /// routes a staff tap here).
    func testAddRestInsertsRestOfSelectedDuration() {
        let vm = makeVM()
        vm.setTimeSignature(beats: 4, unit: 4)
        vm.selectedDuration = .eighth
        vm.restMode = true
        vm.addRest()
        let rest = vm.score.notes.first
        XCTAssertEqual(rest?.isRest, true, "쉼표가 추가돼야 한다")
        XCTAssertEqual(rest?.duration, .eighth, "선택한 길이의 쉼표여야 한다")
    }

    func testAppendAutoAdvancesAcrossBarline() {
        let vm = makeVM()
        vm.setTimeSignature(beats: 4, unit: 4)

        // Three quarters fill beats 0,1,2; then a half note would straddle the
        // barline — it should jump to the next bar with a rest padding the gap.
        vm.selectedDuration = .quarter
        vm.addNote(pitch: .middleC)
        vm.addNote(pitch: .middleC)
        vm.addNote(pitch: .middleC)
        vm.selectedDuration = .half
        vm.addNote(pitch: .middleC)

        // The half note lands on the downbeat of bar 2 (beat 4), not beat 3.
        let half = vm.score.notes.first { !$0.isRest && $0.duration == .half }
        XCTAssertEqual(half?.beatOffset, 4.0, "마디를 넘기는 음표는 다음 마디 첫 박으로")
        XCTAssertTrue(vm.score.isWellFormed, "자동 처리 후 마디는 잘 맞아야 한다")
        XCTAssertTrue(vm.score.overfilledMeasures.isEmpty)
    }

    func testAppendRefusesBeyondTwoMeasures() {
        let vm = makeVM()
        vm.setTimeSignature(beats: 4, unit: 4)
        vm.selectedDuration = .whole
        vm.addNote(pitch: .middleC)   // bar 1 full (4 beats)
        vm.addNote(pitch: .middleC)   // bar 2 full (4 beats)
        let countAfterTwoBars = vm.score.notes.count
        vm.addNote(pitch: .middleC)   // would be bar 3 — must be refused
        XCTAssertEqual(vm.score.notes.count, countAfterTwoBars,
                       "두 마디를 넘는 음표는 추가되지 않아야 한다")
    }

    func testDottedQuarterAppendStaysWellFormed() {
        let vm = makeVM()
        vm.setTimeSignature(beats: 4, unit: 4)
        vm.selectedDuration = .quarter
        vm.selectedDotted = true            // dotted quarter = 1.5 beats
        for _ in 0..<4 { vm.addNote(pitch: .middleC) }
        // Dotted quarters auto-pad across barlines; the result must still have
        // no overfilled bar and no barline-crossing note.
        XCTAssertTrue(vm.score.isWellFormed)
    }

    func testActiveLayerRoutesNotesIndependently() {
        let vm = makeVM()
        vm.setTimeSignature(beats: 4, unit: 4)
        vm.selectedDuration = .quarter
        vm.addNote(pitch: .middleC)      // layer 0, beat 0
        vm.addNote(pitch: .middleC)      // layer 0, beat 1
        vm.activeLayer = 1
        vm.addNote(pitch: Pitch(midi: 64))   // layer 1 — its own cursor starts at 0

        let l0 = vm.score.notes.filter { $0.layer == 0 && !$0.isRest }
        let l1 = vm.score.notes.filter { $0.layer == 1 && !$0.isRest }
        XCTAssertEqual(l0.count, 2)
        XCTAssertEqual(l1.count, 1)
        XCTAssertEqual(l1.first?.beatOffset, 0.0, "새 성부는 0박부터 독립적으로 쌓인다")
    }
    // MARK: - Fixing notes

    /// Four quarter notes C D E F, written the way the piano appends them.
    private func vmWithLine() -> ScoreViewModel {
        let vm = makeVM()
        vm.selectedDuration = .quarter
        for midi in [60, 62, 64, 65] { vm.addNote(pitch: Pitch(midi: midi)) }
        return vm
    }

    private func pitches(_ vm: ScoreViewModel) -> [Int] {
        vm.score.notes.sorted { $0.beatOffset < $1.beatOffset }.map(\.pitch.midi)
    }

    func testUndoStepsBackOneEditAtATime() {
        let vm = vmWithLine()
        let id = vm.score.notes[1].id
        vm.changePitch(of: id, semitones: 1)
        vm.deleteNote(vm.score.notes[0].id)
        vm.undo()
        XCTAssertEqual(pitches(vm), [60, 63, 64, 65], "삭제만 되돌려야 한다")
        vm.undo()
        XCTAssertEqual(pitches(vm), [60, 62, 64, 65], "그다음 음높이 변경을 되돌린다")
        for _ in 0..<4 { vm.undo() }
        XCTAssertTrue(vm.score.notes.isEmpty, "처음까지 되돌릴 수 있다")
        XCTAssertFalse(vm.canUndo)
    }

    /// Picking a note points the keys at it; each key rewrites and moves on,
    /// and past the last note the keys append again.
    func testKeysRewritePickedNoteAndAdvance() {
        let vm = vmWithLine()
        vm.pick(vm.score.notes[1].id)
        vm.addNote(pitch: Pitch(midi: 67))
        vm.addNote(pitch: Pitch(midi: 69))
        XCTAssertEqual(pitches(vm), [60, 67, 69, 65], "고른 음부터 차례로 덮어쓴다")
        XCTAssertEqual(vm.cursorID, vm.score.notes[3].id, "다음 음으로 넘어간다")
        vm.addNote(pitch: Pitch(midi: 71))
        XCTAssertNil(vm.cursorID, "마지막 음을 고치면 덮어쓰기가 끝난다")
        vm.addNote(pitch: Pitch(midi: 72))
        XCTAssertEqual(pitches(vm), [60, 67, 69, 71, 72], "그 뒤로는 이어 쓴다")
    }

    /// A low voice can fix a high note: the name comes from the voice, the
    /// octave from the note being fixed.
    func testSungPitchTakesOctaveFromScore() {
        let vm = vmWithLine()
        vm.pick(vm.score.notes[2].id)          // E4
        vm.addSung(midi: 43)                   // G2, sung low
        XCTAssertEqual(pitches(vm)[2], 67, "G4 로 들어가야 한다")
        vm.pick(vm.score.notes[0].id)          // C4
        vm.addSung(midi: 83)                   // B5
        XCTAssertEqual(pitches(vm)[0], 59, "C4 에 가장 가까운 B 는 B3")
    }

    func testReviewWalksOnlyUnsureNotes() {
        let vm = makeVM()
        let notes = (0..<4).map { ScoreNote(pitch: Pitch(midi: 60 + $0), duration: .quarter,
                                            beatOffset: Double($0)) }
        vm.importNotes(notes, unsure: [notes[1].id, notes[3].id])
        vm.reviewNext()
        XCTAssertEqual(vm.cursorID, notes[1].id)
        vm.confirmCursor()
        XCTAssertEqual(vm.cursorID, notes[3].id, "맞다고 하면 다음 의심 음으로")
        vm.addNote(pitch: Pitch(midi: 70))     // fixing it clears it too
        XCTAssertTrue(vm.unsureIDs.isEmpty)
        vm.undo()
        XCTAssertEqual(vm.unsureIDs, [notes[3].id], "되돌리면 표시도 돌아온다")
    }

    // MARK: - Pitch detection

    private func sine(_ freq: Double, rate: Double = 48_000, count: Int = 2048) -> [Float] {
        (0..<count).map { Float(0.4 * sin(2 * .pi * freq * Double($0) / rate)) }
    }

    func testDetectsSungFrequencies() throws {
        for freq in [98.0, 220.0, 440.0, 880.0] {
            let heard = try XCTUnwrap(PitchDetector.frequency(of: sine(freq), sampleRate: 48_000))
            XCTAssertEqual(heard, freq, accuracy: freq * 0.01, "\(freq) Hz")
        }
    }

    func testSilenceHasNoPitch() {
        XCTAssertNil(PitchDetector.frequency(of: [Float](repeating: 0, count: 2048), sampleRate: 48_000))
    }

}

// MARK: - OMR (experimental auto-transcribe)

final class OMRTests: XCTestCase {

    /// Render a clean synthetic staff with filled, stemmed noteheads sitting on
    /// the given staff-line Y positions.
    private func staffImage(noteYs: [CGFloat],
                            lineYs: [CGFloat] = [60, 80, 100, 120, 140],
                            size: CGSize = CGSize(width: 600, height: 220)) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let c = ctx.cgContext
            c.setFillColor(UIColor.white.cgColor)
            c.fill(CGRect(origin: .zero, size: size))
            c.setStrokeColor(UIColor.black.cgColor)
            c.setLineWidth(2)
            for y in lineYs {
                c.move(to: CGPoint(x: 20, y: y))
                c.addLine(to: CGPoint(x: size.width - 20, y: y))
            }
            c.strokePath()
            c.setFillColor(UIColor.black.cgColor)
            let xs: [CGFloat] = [100, 250, 400]
            for (i, y) in noteYs.enumerated() {
                let x = xs[i]
                c.fillEllipse(in: CGRect(x: x - 11, y: y - 8, width: 22, height: 16))
                c.fill(CGRect(x: x + 9, y: y - 50, width: 3, height: 50))   // stem
            }
        }
    }

    func testTranscribesNotesAndPitches() {
        // Noteheads on the top line (F5=77), middle line (B4=71), bottom line (E4=64).
        let img = staffImage(noteYs: [60, 100, 140])
        let notes = OMR.transcribe(img, maxBeats: 16).notes
        XCTAssertEqual(notes.count, 3, "세 음표를 인식해야 한다")
        XCTAssertEqual(notes.map { $0.pitch.midi }, [77, 71, 64], "F5, B4, E4 순서")
        XCTAssertTrue(notes.allSatisfy { $0.duration == .quarter }, "채운 머리+기둥 → 4분음표")
    }

    func testNoStaffReturnsEmpty() {
        // A blank white image has no staff → nothing to transcribe.
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 200))
        let blank = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        }
        XCTAssertTrue(OMR.transcribe(blank).notes.isEmpty)
    }

}
