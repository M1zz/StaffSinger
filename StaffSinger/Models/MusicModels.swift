//
//  MusicModels.swift
//  StaffSinger
//
//  Core music data model. Everything is expressed in terms that map
//  cleanly to (a) where a note sits on the staff and (b) how the audio
//  engine should schedule it in time.
//

import Foundation

// MARK: - Pitch

/// A pitch expressed as a MIDI note number (0...127). Middle C = 60.
/// We keep the MIDI number as the single source of truth because both
/// the staff layout and the audio engine derive everything from it.
struct Pitch: Equatable, Hashable, Codable {
    var midi: Int
    /// Spelling hint for black keys: when true a black key is written as a flat
    /// of the letter above (D♭) rather than a sharp of the letter below (C♯).
    /// Ignored for white keys. Drives both the drawn accidental and where the
    /// notehead sits on the staff.
    var prefersFlat: Bool = false

    init(midi: Int, prefersFlat: Bool = false) {
        self.midi = max(0, min(127, midi))
        self.prefersFlat = prefersFlat
    }

    private var pitchClass: Int { ((midi % 12) + 12) % 12 }

    /// Letter name without octave, using sharps. e.g. 60 -> "C", 61 -> "C#"
    var nameSharp: String {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        return names[pitchClass]
    }

    /// Letter name using flats. e.g. 61 -> "Db", 70 -> "Bb"
    var nameFlat: String {
        let names = ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]
        return names[pitchClass]
    }

    /// Letter name honoring the chosen spelling.
    var name: String { prefersFlat ? nameFlat : nameSharp }

    /// Solfege (fixed Do) honoring the chosen spelling — handy for singers.
    var solfege: String {
        let sharp = ["도", "도#", "레", "레#", "미", "파", "파#", "솔", "솔#", "라", "라#", "시"]
        let flat  = ["도", "레♭", "레", "미♭", "미", "파", "솔♭", "솔", "라♭", "라", "시♭", "시"]
        return (prefersFlat ? flat : sharp)[pitchClass]
    }

    /// The accidental glyph to draw next to the notehead, or nil for naturals.
    var accidentalSymbol: String? {
        guard isAccidental else { return nil }
        return prefersFlat ? "\u{266D}" /* ♭ */ : "\u{266F}" /* ♯ */
    }

    /// Diatonic letter (C=0, D=1, E=2, F=3, G=4, A=5, B=6), honoring spelling.
    var letterIndex: Int {
        let sharpFold = [0,0,1,1,2,3,3,4,4,5,5,6]
        let flatFold  = [0,1,1,2,2,3,4,4,5,5,6,6]
        return (prefersFlat ? flatFold : sharpFold)[pitchClass]
    }

    /// Semitone offset from the natural of this note's own letter
    /// (+1 = sharp, -1 = flat, 0 = natural). Used to reconcile against a key.
    var alteration: Int {
        let naturalPc = [0,2,4,5,7,9,11][letterIndex]
        var d = pitchClass - naturalPc
        if d > 6 { d -= 12 }
        if d < -6 { d += 12 }
        return d
    }

    /// Scientific octave. MIDI 60 (Middle C) is octave 4.
    var octave: Int { midi / 12 - 1 }

    /// 독일 · 북유럽 · 체코 · 폴란드는 시를 H, 내림나를 B 로 부른다. 조 이름 번역(나장조 = "H-Dur")이 그 말이다.
    private static let callsBNaturalH = String(localized: "나장조").hasPrefix("H")

    /// 화면에 적는 음 이름. 글로 적는 악보(`ScoreTextFormat`)는 어디서나 `name` 을 쓴다.
    var displayName: String {
        guard Self.callsBNaturalH, letterIndex == 6 else { return name }
        return alteration == -1 ? "B" : name.replacingOccurrences(of: "B", with: "H")
    }

    /// Display label like "C4", "C#5", or "Bb3".
    var label: String { "\(displayName)\(octave)" }

    /// VoiceOver 가 읽을 이름. "C#4" 의 '#'·'b' 를 말로 풀어 "C 샵 4" 처럼 읽힌다.
    var accessibilityLabel: String {
        let saysH = Self.callsBNaturalH && letterIndex == 6
        if saysH, alteration == -1 { return "B \(octave)" }
        let letter = saysH ? "H" : ["C", "D", "E", "F", "G", "A", "B"][letterIndex]
        let spelled: String
        switch alteration {
        case 1:  spelled = String(localized: "\(letter) 샵")
        case -1: spelled = String(localized: "\(letter) 플랫")
        default: spelled = letter
        }
        return "\(spelled) \(octave)"
    }

    /// True if this pitch is a black key (needs an accidental on a C-major staff).
    var isAccidental: Bool {
        [1, 3, 6, 8, 10].contains(pitchClass)
    }

    static let middleC = Pitch(midi: 60)
}

// MARK: - Clef

/// Which clef the staff is drawn in. A clef fixes what pitch the top staff
/// line represents — everything else (note positions, stem direction, where
/// the key-signature accidentals sit) is derived from that.
enum Clef: String, CaseIterable, Codable, Identifiable {
    case treble   // 높은음자리표 (사 음자리표, G clef)
    case alto     // 가온음자리표 (다 음자리표, C clef — 가운데 줄 = 가온 다 C4)
    case bass     // 낮은음자리표 (바 음자리표, F clef)

    var id: String { rawValue }

    /// MIDI pitch sitting on the TOP staff line.
    var topLineMidi: Int {
        switch self {
        case .treble: return 77   // F5
        case .alto:   return 67   // G4 (가운데 줄이 C4)
        case .bass:   return 57   // A3
        }
    }

    /// MIDI pitch on the MIDDLE staff line — the pivot for stem direction
    /// (notes below it point their stems up, the rest point down).
    var middleLineMidi: Int {
        switch self {
        case .treble: return 71   // B4
        case .alto:   return 60   // C4 (가온 다)
        case .bass:   return 50   // D3
        }
    }

    /// Octave shift (semitones) applied to the treble key-signature reference
    /// pitches so the accidentals land on this clef's staff in the usual spot.
    var keySignatureOctaveShift: Int {
        switch self {
        case .treble: return 0
        case .alto:   return -12
        case .bass:   return -24
        }
    }

    /// Korean name for the settings UI.
    var displayName: String {
        switch self {
        case .treble: return String(localized: "높은음자리표")
        case .alto:   return String(localized: "가온음자리표")
        case .bass:   return String(localized: "낮은음자리표")
        }
    }
}

// MARK: - Duration

/// Rhythmic value of a note. `beats` is in quarter-note units so the
/// scheduler can convert to seconds with the current tempo.
enum NoteDuration: String, CaseIterable, Codable, Identifiable {
    case whole
    case half
    case quarter
    case eighth
    case sixteenth

    var id: String { rawValue }

    /// Length in quarter-note beats (4/4 assumption for the beat unit).
    var beats: Double {
        switch self {
        case .whole: return 4.0
        case .half: return 2.0
        case .quarter: return 1.0
        case .eighth: return 0.5
        case .sixteenth: return 0.25
        }
    }

    /// Short label for the toolbar.
    var symbol: String {
        switch self {
        case .whole: return "𝅝"
        case .half: return "𝅗𝅥"
        case .quarter: return "♩"
        case .eighth: return "♪"
        case .sixteenth: return "𝅘𝅥𝅯"
        }
    }

    var displayName: String {
        switch self {
        case .whole: return String(localized: "온음표")
        case .half: return String(localized: "2분음표")
        case .quarter: return String(localized: "4분음표")
        case .eighth: return String(localized: "8분음표")
        case .sixteenth: return String(localized: "16분음표")
        }
    }
}

// MARK: - Key signature

/// A key signature expressed as a signed count of accidentals:
/// positive = that many sharps, negative = that many flats, 0 = C major.
/// Sharps are added in the order F C G D A E B (파 도 솔 레 라 미 시);
/// flats in the order B E A D G C F (시 미 라 레 솔 도 파).
struct KeySignature {
    var count: Int

    // Diatonic letter indices in the order accidentals are applied.
    static let sharpOrder = [3, 0, 4, 1, 5, 2, 6]   // F C G D A E B
    static let flatOrder  = [6, 2, 5, 1, 4, 0, 3]   // B E A D G C F

    /// Reference natural pitches (MIDI) where each glyph sits on a treble staff.
    static let sharpRefMidi = [77, 72, 79, 74, 69, 76, 71] // F5 C5 G5 D5 A4 E5 B4
    static let flatRefMidi  = [71, 76, 69, 74, 67, 72, 65] // B4 E5 A4 D5 G4 C5 F4

    /// The alteration (+1 sharp, -1 flat, 0) this key applies to a letter.
    func alteration(forLetter letter: Int) -> Int {
        if count > 0 {
            return Self.sharpOrder.prefix(min(count, 7)).contains(letter) ? 1 : 0
        } else if count < 0 {
            return Self.flatOrder.prefix(min(-count, 7)).contains(letter) ? -1 : 0
        }
        return 0
    }

    /// The major key's name the way the language says it: "사장조", "G major", "ト長調", "G-Dur".
    var name: String {
        let sharps = [String(localized: "다장조"),
                      String(localized: "사장조"),
                      String(localized: "라장조"),
                      String(localized: "가장조"),
                      String(localized: "마장조"),
                      String(localized: "나장조"),
                      String(localized: "올림바장조"),
                      String(localized: "올림다장조")]
        let flats = [String(localized: "다장조"),
                      String(localized: "바장조"),
                      String(localized: "내림나장조"),
                      String(localized: "내림마장조"),
                      String(localized: "내림가장조"),
                      String(localized: "내림라장조"),
                      String(localized: "내림사장조"),
                      String(localized: "내림다장조")]
        return count >= 0 ? sharps[min(count, 7)] : flats[min(-count, 7)]
    }

    /// Name with its accidentals for the pickers, e.g. "사장조 (♯1)". The isolate marks keep "♯1" in order in Arabic.
    var label: String {
        count == 0 ? name : "\(name) (\u{2066}\(shortLabel)\u{2069})"
    }

    /// Compact label for the header, e.g. "♯2" / "♭3" / "" for C major.
    var shortLabel: String {
        if count == 0 { return "" }
        return count > 0 ? "♯\(count)" : "♭\(-count)"
    }
}

// MARK: - ScoreNote

/// A single musical event placed on the staff.
///
/// A "chord" is modeled as several `ScoreNote`s that share the same
/// `beatOffset` (they start at the same time). This keeps the model flat
/// and makes both editing and scheduling trivial.
struct ScoreNote: Identifiable, Equatable, Codable {
    var id = UUID()
    var pitch: Pitch
    var duration: NoteDuration
    /// Start time of this note, measured in quarter-note beats from the
    /// very beginning of the score.
    var beatOffset: Double
    /// A rest occupies time but produces no sound.
    var isRest: Bool = false
    /// A dot lengthens the note by half its value (a dotted quarter = 1.5 beats).
    var dotted: Bool = false
    /// Which voice / layer this note belongs to (0 = melody). Notes in different
    /// layers that share a beat form a chord; each layer is drawn in its own color.
    var layer: Int = 0
    /// Part of a triplet (셋잇단음표): three of these fit where two normally would,
    /// so the value is scaled by 2/3 (an eighth-triplet is 1/3 beat).
    var triplet: Bool = false

    /// Effective length in quarter-note beats, accounting for any dot or triplet.
    var beats: Double {
        duration.beats * (dotted ? 1.5 : 1.0) * (triplet ? 2.0 / 3.0 : 1.0)
    }

    /// Human label like "4분음표", "점4분음표", or "셋잇단8분음표".
    var durationLabel: String {
        switch (triplet, dotted) {
        case (true, true):  return String(localized: "셋잇단점\(duration.displayName)")
        case (true, false): return String(localized: "셋잇단\(duration.displayName)")
        case (false, true): return String(localized: "점\(duration.displayName)")
        default:            return duration.displayName
        }
    }
}

// MARK: - Score

/// The whole document. Notes are stored as a flat, time-ordered list.
/// Saved between launches (→ ScoreViewModel), so a field added later must be optional
/// or an older file won't open.
struct Score: Codable, Equatable {
    /// The time signatures offered in the settings.
    static let timeSignatures = ["4/4", "3/4", "2/4", "6/8", "2/2", "3/8"]

    var title: String = String(localized: "새 악보")
    /// Beats per minute (quarter note gets the beat).
    var tempo: Double = 90
    /// Numerator / denominator of the time signature, e.g. 4/4, 3/4, 6/8.
    var beatsPerMeasure: Int = 4
    var beatUnit: Int = 4
    /// Signed accidental count: + sharps, − flats, 0 = C major.
    var keySignature: Int = 0
    /// Which clef the staff is drawn in.
    var clef: Clef = .treble
    var notes: [ScoreNote] = []

    /// Total length of the score in beats (where the last sound ends).
    var totalBeats: Double {
        notes.map { $0.beatOffset + $0.beats }.max() ?? 0
    }

    /// How many quarter-note beats one measure spans, accounting for the
    /// beat unit (so 6/8 -> 3.0 quarter beats per measure).
    var quarterBeatsPerMeasure: Double {
        Double(beatsPerMeasure) * (4.0 / Double(beatUnit))
    }

    /// Notes grouped by their start beat — i.e. chords collapsed together.
    /// Returned sorted by time. Used by the scheduler.
    var chordGroups: [(beat: Double, notes: [ScoreNote])] {
        let grouped = Dictionary(grouping: notes) { $0.beatOffset }
        return grouped
            .map { (beat: $0.key, notes: $0.value) }
            .sorted { $0.beat < $1.beat }
    }
}

// MARK: - Measure validation

/// Tolerance for comparing beat positions/lengths (they're built from halves
/// and quarters, but floating point still drifts).
private let beatEpsilon = 1e-6

/// One voice's event at a start beat — used to validate each layer on its own.
private struct LayerBeat: Hashable { let layer: Int; let beat: Double }

extension Score {
    /// One measure's worth of quarter-note beats (e.g. 4.0 for 4/4, 3.0 for 6/8).
    var measureCapacity: Double { quarterBeatsPerMeasure }

    /// Beats occupying each measure, keyed by measure index (0-based). Each voice
    /// is summed independently and the measure's load is the heaviest voice — so
    /// two full voices in a bar read as full, not double. A chord within a voice
    /// (same layer + beat) counts once as its longest member.
    func measureLoads() -> [Int: Double] {
        guard measureCapacity > 0 else { return [:] }
        let cap = measureCapacity
        let grouped = Dictionary(grouping: notes) { LayerBeat(layer: $0.layer, beat: $0.beatOffset) }
        var perMeasureLayer: [Int: [Int: Double]] = [:]
        for (key, ns) in grouped {
            let dur = ns.map { $0.beats }.max() ?? 0
            let m = Int((key.beat + beatEpsilon) / cap)
            perMeasureLayer[m, default: [:]][key.layer, default: 0] += dur
        }
        return perMeasureLayer.mapValues { $0.values.max() ?? 0 }
    }

    /// Measures where some voice holds more than one bar's worth of beats — the
    /// "5 beats in a 4/4 bar" bug. Sorted ascending.
    var overfilledMeasures: [Int] {
        measureLoads()
            .filter { $0.value > measureCapacity + beatEpsilon }
            .keys.sorted()
    }

    /// Start beats of voice events whose sounding length runs past the next
    /// barline (in real notation these should be split and tied). Sorted.
    var barlineCrossings: [Double] {
        guard measureCapacity > 0 else { return [] }
        let cap = measureCapacity
        let grouped = Dictionary(grouping: notes) { LayerBeat(layer: $0.layer, beat: $0.beatOffset) }
        var result: Set<Double> = []
        for (key, ns) in grouped {
            let dur = ns.map { $0.beats }.max() ?? 0
            guard dur > beatEpsilon else { continue }
            let startMeasure = Int((key.beat + beatEpsilon) / cap)
            let nextBar = Double(startMeasure + 1) * cap
            if key.beat + dur > nextBar + beatEpsilon { result.insert(key.beat) }
        }
        return result.sorted()
    }

    /// True when every measure is exactly filled (no overflow) and nothing
    /// crosses a barline. Empty scores are trivially well-formed.
    var isWellFormed: Bool {
        overfilledMeasures.isEmpty && barlineCrossings.isEmpty
    }
}
