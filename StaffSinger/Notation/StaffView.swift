//
//  StaffView.swift
//  StaffSinger
//
//  A clean two-measure music sheet, centered both ways in whatever space
//  it's given. Press the staff to place a note: a faint ghost follows the
//  finger and the note commits when the finger lifts.
//

import SwiftUI
import UIKit
import LeeoKit

/// Distinct color per voice / layer (0 = melody). Shared by the staff and the
/// toolbar's layer picker so a note's color always matches its voice button.
func noteLayerColor(_ layer: Int) -> Color {
    let palette: [Color] = [.primary, .purple, .teal]
    return palette[((layer % palette.count) + palette.count) % palette.count]
}

struct StaffView: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    /// Hold-and-hum input, offered in the note editor.
    @ObservedObject var hum: PitchListener
    /// Shade the column the keys will rewrite (only while the piano is up).
    var showsCursor = false
    /// 새 디자인: 흰 종이에 먹색 음표, 지금 울리는 음만 주황 (→ InkEditor.swift).
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    private let lineSpacing: CGFloat = 18
    private let noteRadius: CGFloat = 7

    // Live preview while a finger is pressed on the staff. The note is only
    // committed when the finger lifts; until then we show a faint ghost and
    // sound/buzz each time the pitch under the finger changes.
    @State private var previewPitch: Pitch? = nil
    /// Pitch currently under the finger while dragging an existing note.
    @State private var movingPitch: Pitch? = nil
    @State private var haptics = UISelectionFeedbackGenerator()
    @State private var commitHaptic = UIImpactFeedbackGenerator(style: .light)
    @State private var deleteHaptic = UIImpactFeedbackGenerator(style: .heavy)
    @State private var editHaptic = UIImpactFeedbackGenerator(style: .medium)

    /// The note whose long-press editor (change length / delete) is open, and
    /// the on-screen point its glyph sits at (so the popover can anchor to it).
    @State private var editingNoteID: UUID? = nil
    @State private var editingAnchor: CGPoint = .zero
    /// A staff press that began during playback: it stops playback on release
    /// instead of placing a note.
    @State private var pressStopsPlayback = false

    private let staffSpace = "staff"

    /// Geometry for exactly two measures, centered in the given width.
    private struct Metrics {
        let leftEdge: CGFloat     // where the staff lines start
        let rightEdge: CGFloat    // where the staff lines (final barline) end
        let musicStartX: CGFloat  // x of beat 0 (just after the time signature)
        let beatWidth: CGFloat    // px per quarter-note beat
        let measureBeats: CGFloat // quarter beats in one measure
        var beatLimit: CGFloat { measureBeats * 2 }   // two measures
    }

    private func metrics(width: CGFloat) -> Metrics {
        let sideMargin: CGFloat = 30
        // Widen the clef gutter to make room for the key-signature accidentals.
        // The C/F clef glyphs are wider than the treble, so they need a roomier
        // gutter or the time signature crowds them.
        let keyCount = min(7, abs(vm.score.keySignature))
        let clefBase: CGFloat = vm.score.clef == .treble ? 56 : 78
        let clefSpace: CGFloat = clefBase + CGFloat(keyCount) * 12
        let measureBeats = max(1, CGFloat(vm.score.quarterBeatsPerMeasure))
        let leftEdge = sideMargin
        let rightEdge = width - sideMargin
        let musicStartX = leftEdge + clefSpace
        let beatWidth = (rightEdge - musicStartX) / (2 * measureBeats)
        return Metrics(leftEdge: leftEdge, rightEdge: rightEdge,
                       musicStartX: musicStartX, beatWidth: beatWidth,
                       measureBeats: measureBeats)
    }

    var body: some View {
        // 큰 화면(iPad)에서는 iPhone 가로 화면 크기로 그린 오선을 통째로 키운다.
        // 음표 · 기호 크기가 오선 간격에 맞춰 있어 한 배율로 같이 커진다. iPhone 은 1배.
        GeometryReader { outer in
            let k = Self.zoom(for: outer.size)
            staff
                .frame(width: outer.size.width / k, height: outer.size.height / k)
                .scaleEffect(k, anchor: .topLeading)
        }
        .background(newDesign ? InkPalette.paper : Color(.systemBackground))
        // 악보는 어느 언어에서도 왼쪽에서 오른쪽으로 흐른다 (아랍어에서도 뒤집지 않는다).
        .environment(\.layoutDirection, .leftToRight)
    }

    /// iPhone 가로(약 960 x 520pt)보다 넓은 만큼 키운다. 최대 1.6배.
    static func zoom(for size: CGSize) -> CGFloat {
        min(max(min(size.width / 960, size.height / 520), 1), 1.6)
    }

    private var staff: some View {
        GeometryReader { geo in
            // Center the five staff lines vertically in the available height.
            let topLineY = max(lineSpacing * 2,
                               (geo.size.height - 4 * lineSpacing) / 2)
            let layout = StaffLayout(lineSpacing: lineSpacing, topLineY: topLineY,
                                     clef: vm.score.clef)
            let m = metrics(width: geo.size.width)
            let beams = beamData(layout: layout, m: m)

            ZStack(alignment: .topLeading) {
                Group {
                    staffLines(layout: layout, m: m)
                    barlines(layout: layout, m: m)
                    clef(layout: layout, m: m)
                    keySignatureView(layout: layout, m: m)
                }
                .accessibilityHidden(true)
                tapCatcher(layout: layout)        // empty-staff taps (add) — below notes
                    .accessibilityHidden(true)    // VoiceOver 는 건반으로 음을 넣는다
                clefMenu(layout: layout, m: m)    // tap the clef to switch it
                beamLayer(beams.groups, layout: layout)             // stems + beams
                    .accessibilityHidden(true)
                noteLayer(layout: layout, m: m,
                          beamedIDs: beams.beamedIDs)               // notes on top
                tripletLayer(tripletGroups(layout: layout, m: m,
                                           beamedIDs: beams.beamedIDs))   // "3" markers
                    .accessibilityHidden(true)
                ghostLayer(layout: layout, m: m)
                    .accessibilityHidden(true)
                measureWarnings(layout: layout, m: m)  // red barline + "초과" badge
                editorOverlay(geo: geo)           // long-press editor — top-most
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: staffSpace)
        }
    }

    // MARK: - Staff lines

    private func staffLines(layout: StaffLayout, m: Metrics) -> some View {
        Canvas { ctx, _ in
            for y in layout.lineYs {
                var path = Path()
                path.move(to: CGPoint(x: m.leftEdge, y: y))
                path.addLine(to: CGPoint(x: m.rightEdge, y: y))
                ctx.stroke(path, with: .color(.primary.opacity(0.55)), lineWidth: 1)
            }
        }
    }

    // MARK: - Barlines (start, middle, final) for exactly two measures

    private func barlines(layout: StaffLayout, m: Metrics) -> some View {
        Canvas { ctx, _ in
            let top = layout.lineYs.first ?? layout.topLineY
            let bottom = layout.bottomLineY

            func bar(at x: CGFloat, width: CGFloat) {
                var path = Path()
                path.move(to: CGPoint(x: x, y: top))
                path.addLine(to: CGPoint(x: x, y: bottom))
                ctx.stroke(path, with: .color(.primary.opacity(0.6)), lineWidth: width)
            }

            // Opening barline, end of measure 1, and a heavier final barline.
            bar(at: m.musicStartX, width: 1)
            bar(at: m.musicStartX + m.measureBeats * m.beatWidth, width: 1)
            bar(at: m.rightEdge, width: 2.5)
        }
    }

    // MARK: - Clef glyph + time signature

    private func clef(layout: StaffLayout, m: Metrics) -> some View {
        ZStack(alignment: .topLeading) {
            clefGlyph(layout: layout, m: m)

            VStack(spacing: -6) {
                Text("\(vm.score.beatsPerMeasure)")
                Text("\(vm.score.beatUnit)")
            }
            .font(.system(size: 27, weight: .bold, design: .serif))
            .foregroundColor(.primary)
            .position(x: m.musicStartX - 18, y: layout.topLineY + 2 * layout.lineSpacing)
        }
    }

    /// The clef symbol itself, sized and anchored to its reference line:
    /// 𝄞 curls on the G4 line (treble), 𝄢's dots straddle the F3 line (bass),
    /// 𝄡 centers on the middle C4 line (alto). Glyph metrics are tuned by eye
    /// against the rendered staff.
    @ViewBuilder
    private func clefGlyph(layout: StaffLayout, m: Metrics) -> some View {
        let s = layout.lineSpacing
        let topY = layout.topLineY
        let midLineY = topY + 2 * s
        switch vm.score.clef {
        case .treble:
            // 𝄞 — visual center sits ~10pt below its text-box center, so lift
            // the box to land the curl on the middle line (measured at runtime).
            Text("\u{1D11E}")
                .font(.system(size: 84))
                .foregroundColor(.primary)
                .position(x: m.leftEdge + 18, y: midLineY - 6)
        case .bass:
            // 𝄢 — the two dots hug the F3 line (second from the top).
            Text("\u{1D122}")
                .font(.system(size: 60))
                .foregroundColor(.primary)
                .position(x: m.leftEdge + 20, y: topY + s + 6)
        case .alto:
            // 𝄡 — the inner cusp points at the middle (C4) line.
            Text("\u{1D121}")
                .font(.system(size: 62))
                .foregroundColor(.primary)
                .position(x: m.leftEdge + 20, y: midLineY)
        }
    }

    /// The clef glyph is also the place to change it: tap → pick treble, alto
    /// or bass. Same choice as in Settings, just where people look for it.
    private func clefMenu(layout: StaffLayout, m: Metrics) -> some View {
        Menu {
            Picker("음자리표", selection: Binding(
                get: { vm.score.clef },
                set: { vm.setClef($0) })) {
                ForEach(Clef.allCases) { c in
                    Text(c.displayName).tag(c)
                }
            }
        } label: {
            Color.clear
                .frame(width: 44, height: layout.lineSpacing * 6)
                .contentShape(Rectangle())
        }
        .position(x: m.leftEdge + 20, y: layout.topLineY + 2 * layout.lineSpacing)
        .accessibilityLabel(vm.score.clef.displayName)
        .accessibilityHint(Text("음자리표 바꾸기"))
    }

    // MARK: - Key signature (accidentals after the clef)

    @ViewBuilder
    private func keySignatureView(layout: StaffLayout, m: Metrics) -> some View {
        let count = vm.score.keySignature
        if count != 0 {
            let n = min(7, abs(count))
            let useFlats = count < 0
            // The treble reference pitches, dropped into the current clef's
            // octave so the accidentals sit on the conventional line/space.
            let shift = vm.score.clef.keySignatureOctaveShift
            let refs = (useFlats ? KeySignature.flatRefMidi : KeySignature.sharpRefMidi)
                .map { $0 + shift }
            let glyph = useFlats ? "\u{266D}" : "\u{266F}"   // ♭ / ♯
            ForEach(0..<n, id: \.self) { i in
                let yy = layout.y(for: Pitch(midi: refs[i]))
                Text(glyph)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.primary)
                    .position(x: m.leftEdge + 40 + CGFloat(i) * 12,
                              y: useFlats ? yy - 3 : yy)
            }
        }
    }

    // MARK: - Measure overflow warnings

    /// Flag any visible measure that holds more than one bar's worth of beats
    /// (the "5 beats in a 4/4 bar" case): a red closing barline and a badge.
    @ViewBuilder
    private func measureWarnings(layout: StaffLayout, m: Metrics) -> some View {
        let cap = vm.score.measureCapacity
        let loads = vm.score.measureLoads()
        ForEach(0..<2, id: \.self) { idx in
            let load = loads[idx] ?? 0
            if cap > 0, load > cap + 0.0001 {
                let x0 = m.musicStartX + CGFloat(idx) * m.measureBeats * m.beatWidth
                let x1 = x0 + m.measureBeats * m.beatWidth
                let midY = layout.topLineY + 2 * layout.lineSpacing

                // Closing barline of the overfilled measure, in red.
                Rectangle()
                    .fill(Color.red)
                    .frame(width: 2.5, height: 4 * layout.lineSpacing)
                    .position(x: x1, y: midY)

                // Badge above the measure.
                Text("⚠︎ \(beatText(load))/\(beatText(cap))박")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color.red))
                    .foregroundColor(.white)
                    .position(x: (x0 + x1) / 2, y: layout.topLineY - 18)
            }
        }
    }

    /// Compact beat count: "4", "1.5", "4.5".
    private func beatText(_ v: Double) -> String {
        v == v.rounded() ? "\(Int(v))" : String(format: "%g", v)
    }

    // MARK: - Notes (only those within the two visible measures)

    /// The start beat of the group currently sounding, for the play highlight.
    private var activeBeat: Double? { audio.currentBeat }

    private func noteLayer(layout: StaffLayout, m: Metrics,
                           beamedIDs: Set<UUID>) -> some View {
        // Flat iteration keyed by note id keeps each note's drag stable even
        // as beats/chords shift around it.
        ForEach(vm.score.notes) { note in
            if CGFloat(note.beatOffset) < m.beatLimit {
                let x = m.musicStartX + CGFloat(note.beatOffset) * m.beatWidth + 16
                let y = layout.y(for: note.pitch)
                let isActive = activeBeat.map { abs($0 - note.beatOffset) < 0.001 } ?? false

                ZStack {
                    NoteGlyph(
                        note: note, x: x, layout: layout, radius: noteRadius,
                        isSelected: vm.selectedNoteID == note.id, isActive: isActive,
                        isCursor: showsCursor && vm.cursorID == note.id,
                        isUnsure: vm.unsureIDs.contains(note.id),
                        beamed: beamedIDs.contains(note.id),
                        keySignature: vm.score.keySignature,
                        ink: newDesign
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                    // Compact hit target: tap = select, long-press = open the
                    // length/delete editor, drag = move (pitch by Y, beat by X).
                    // During playback a tap stops right on that note.
                    Color.clear
                        .frame(width: 46, height: 46)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if audio.isPlaying {
                                vm.stopAndPick(note.id)
                            } else {
                                vm.pick(note.id)
                                if !note.isRest { audio.audition(note.pitch) }
                            }
                        }
                        .onLongPressGesture(minimumDuration: 0.4) {
                            openEditor(note.id, at: CGPoint(x: x, y: y))
                        }
                        .gesture(noteDrag(note: note, layout: layout, m: m))
                        // VoiceOver·음성 명령: 음표 하나가 한 요소. 눌러 선택·듣기,
                        // 위아래로 쓸어 반음씩 옮기고, 동작으로 길이 편집·삭제.
                        .accessibilityElement()
                        .accessibilityLabel(noteAccessibilityLabel(note))
                        .accessibilityAddTraits(vm.selectedNoteID == note.id ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction {
                            vm.pick(note.id)
                            if !note.isRest { audio.audition(note.pitch) }
                        }
                        .accessibilityAdjustableAction { direction in
                            guard !note.isRest else { return }
                            vm.pick(note.id)
                            vm.changePitch(of: note.id, semitones: direction == .increment ? 1 : -1)
                        }
                        .accessibilityAction(named: "편집") {
                            openEditor(note.id, at: CGPoint(x: x, y: y))
                        }
                        .accessibilityAction(named: "삭제") {
                            deleteHaptic.impactOccurred()
                            vm.deleteNote(note.id)
                        }
                        .position(x: x, y: y)
                }
            }
        }
    }

    private func openEditor(_ id: UUID, at anchor: CGPoint) {
        editHaptic.impactOccurred()
        vm.pick(id)
        editingAnchor = anchor
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
            editingNoteID = id
        }
    }

    /// "C 샵 4, 점4분음표" / "쉼표, 4분음표" (+ 두 번째 성부부터는 "성부 2").
    private func noteAccessibilityLabel(_ note: ScoreNote) -> String {
        var parts = [note.isRest ? String(localized: "쉼표") : note.pitch.accessibilityLabel,
                     note.durationLabel]
        if note.layer > 0 { parts.append(String(localized: "성부 \(note.layer + 1)", locale: .app)) }
        if vm.unsureIDs.contains(note.id) { parts.append(String(localized: "확인 필요")) }
        return parts.joined(separator: ", ")
    }

    /// Drag an existing note: vertical changes pitch, horizontal changes beat
    /// (snapped). Sounds + buzzes whenever the pitch changes.
    private func noteDrag(note: ScoreNote, layout: StaffLayout, m: Metrics) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(staffSpace))
            .onChanged { value in
                if movingPitch == nil {              // drag just began
                    vm.checkpoint()
                    vm.pick(note.id)
                }
                let newPitch = vm.keyed(layout.pitch(forY: value.location.y))

                let snap = 0.5
                let raw = Double((value.location.x - m.musicStartX) / m.beatWidth)
                let beat = min(max(0, (raw / snap).rounded() * snap),
                               Double(m.beatLimit) - 0.25)

                if movingPitch != newPitch {
                    movingPitch = newPitch
                    vm.liveReadout = newPitch        // big bottom read-out
                    if !note.isRest {
                        audio.previewNote(newPitch)
                    }
                    haptics.selectionChanged()
                    haptics.prepare()
                }
                vm.moveNote(note.id, toPitch: newPitch, toBeat: beat)
            }
            .onEnded { _ in
                audio.endPreview()
                movingPitch = nil
                vm.liveReadout = nil
                commitHaptic.impactOccurred()
            }
    }

    // MARK: - Press → drag → release to add

    /// Press anywhere on the staff to start placing a note. While the finger
    /// is down we show a faint ghost at the snapped pitch and re-sound + buzz
    /// every time the pitch changes. Lifting the finger commits the note.
    private func tapCatcher(layout: StaffLayout) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if audio.isPlaying { pressStopsPlayback = true }
                        guard !pressStopsPlayback else { return }
                        let pitch = vm.keyed(layout.pitch(forY: value.location.y))
                        if previewPitch != pitch {
                            if previewPitch == nil { haptics.prepare() }
                            previewPitch = pitch
                            vm.liveReadout = pitch           // big bottom read-out
                            audio.previewNote(pitch)        // sound on change
                            haptics.selectionChanged()      // haptic on change
                            haptics.prepare()
                        }
                    }
                    .onEnded { value in
                        // Tapping during playback: stop on the note sounding now.
                        if pressStopsPlayback {
                            pressStopsPlayback = false
                            vm.stopAndPick()
                            return
                        }
                        let committed = previewPitch ?? vm.keyed(layout.pitch(forY: value.location.y))
                        audio.endPreview()
                        previewPitch = nil
                        vm.liveReadout = nil
                        vm.dropCursor()                      // the staff always appends
                        vm.addNote(pitch: committed)         // commit on release
                        commitHaptic.impactOccurred()
                    }
            )
    }

    // MARK: - Ghost preview

    /// While a finger is down we preview the note at the position it will
    /// ACTUALLY land (not under the finger), plus a full-width guide line at
    /// the chosen pitch and a clear read-out — so nothing is hidden by the hand.
    @ViewBuilder
    private func ghostLayer(layout: StaffLayout, m: Metrics) -> some View {
        if let pitch = previewPitch {
            let landingBeat = (vm.chordMode && vm.selectedNote != nil)
                ? vm.selectedNote!.beatOffset : vm.appendBeat
            let clamped = min(landingBeat, Double(m.beatLimit) - 0.25)
            let lx = m.musicStartX + CGFloat(clamped) * m.beatWidth + 16
            GhostPreview(pitch: pitch, pitchY: layout.y(for: pitch),
                         landingX: lx, leftEdge: m.leftEdge, rightEdge: m.rightEdge,
                         layout: layout, radius: noteRadius, ink: newDesign)
        }
    }

    // MARK: - Long-press editor (change length / delete)

    /// A floating card that pops up over a long-pressed note, letting the user
    /// swap its duration or delete it. Tapping anywhere else dismisses it.
    @ViewBuilder
    private func editorOverlay(geo: GeometryProxy) -> some View {
        if let id = editingNoteID,
           let note = vm.score.notes.first(where: { $0.id == id }) {
            // Dim + dismiss catcher behind the card.
            Color.black.opacity(0.06)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismissEditor() }
                .accessibilityElement()
                .accessibilityLabel("닫기")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { dismissEditor() }

            NoteEditorPopover(
                note: note,
                ink: newDesign,
                hum: hum,
                keySignature: vm.score.keySignature,
                onSung: { midi in
                    vm.pick(id)
                    vm.addSung(midi: midi)
                },
                onPick: { dur in
                    editHaptic.impactOccurred()
                    vm.changeDuration(of: id, to: dur)
                },
                onAccidental: { semitones in
                    editHaptic.impactOccurred()
                    vm.changePitch(of: id, semitones: semitones)
                },
                onToggleDot: {
                    editHaptic.impactOccurred()
                    vm.toggleDot(of: id)
                },
                onDelete: {
                    deleteHaptic.impactOccurred()
                    dismissEditor()
                    vm.deleteNote(id)
                }
            )
            .position(editorPosition(in: geo.size))
            .transition(.scale(scale: 0.85).combined(with: .opacity))
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { dismissEditor() }
        }
    }

    /// Anchor the card just above the note, flipping below it when there's no
    /// room, and keeping it clear of the screen edges.
    private func editorPosition(in size: CGSize) -> CGPoint {
        let halfWidth: CGFloat = 272
        let halfHeight: CGFloat = 36
        let gap: CGFloat = 64
        let x = min(max(halfWidth + 8, editingAnchor.x), size.width - halfWidth - 8)
        var y = editingAnchor.y - gap
        if y - halfHeight < 8 { y = editingAnchor.y + gap }   // not enough room above
        return CGPoint(x: x, y: y)
    }

    private func dismissEditor() {
        withAnimation(.easeOut(duration: 0.18)) { editingNoteID = nil }
    }

    // MARK: - Beaming (auto-connect eighth / sixteenth notes within a beat)

    /// One stemmed column of the music — a single note or a whole chord that
    /// shares a start beat. Beams join consecutive columns.
    private struct BeamColumn {
        let x: CGFloat
        let topY: CGFloat       // highest notehead (smallest y)
        let bottomY: CGFloat    // lowest notehead (largest y)
        let avgMidi: Double
        let isSixteenth: Bool
        let ids: [UUID]
    }

    private struct BeamGroup {
        let columns: [BeamColumn]
        let stemUp: Bool
    }

    /// Group consecutive eighth/sixteenth columns that fall in the same beat,
    /// so they can be drawn with a shared beam instead of separate flags.
    /// Returns the groups (≥2 columns each) plus the set of note ids that are
    /// beamed, so `NoteGlyph` can skip their individual stems/flags.
    private func beamData(layout: StaffLayout, m: Metrics) -> (groups: [BeamGroup], beamedIDs: Set<UUID>) {
        let columns = vm.score.chordGroups.filter { $0.beat < Double(m.beatLimit) }

        var runs: [[BeamColumn]] = []
        var current: [BeamColumn] = []
        var currentUnit: Int? = nil

        func flush() {
            if current.count >= 2 { runs.append(current) }
            current = []
            currentUnit = nil
        }

        for g in columns {
            let voiced = g.notes.filter { !$0.isRest }
            let beamable = voiced.contains { $0.duration == .eighth || $0.duration == .sixteenth }
            guard beamable else { flush(); continue }

            let unit = Int((g.beat + 0.0001).rounded(.down))   // one beam per quarter beat
            if let cu = currentUnit, cu != unit { flush() }

            let ys = voiced.map { layout.y(for: $0.pitch) }
            let col = BeamColumn(
                x: m.musicStartX + CGFloat(g.beat) * m.beatWidth + 16,
                topY: ys.min() ?? 0,
                bottomY: ys.max() ?? 0,
                avgMidi: Double(voiced.map { $0.pitch.midi }.reduce(0, +)) / Double(voiced.count),
                isSixteenth: voiced.contains { $0.duration == .sixteenth },
                ids: voiced.map { $0.id })
            current.append(col)
            currentUnit = unit
        }
        flush()

        var beamedIDs = Set<UUID>()
        let groups = runs.map { run -> BeamGroup in
            run.forEach { beamedIDs.formUnion($0.ids) }
            let avg = run.map { $0.avgMidi }.reduce(0, +) / Double(run.count)
            // Below the middle line → stems up.
            return BeamGroup(columns: run, stemUp: avg < Double(layout.clef.middleLineMidi))
        }
        return (groups, beamedIDs)
    }

    // MARK: - Triplet markers (셋잇단음표)

    private struct TripletGroup {
        let xL: CGFloat       // x of the first notehead column
        let xR: CGFloat       // x of the last notehead column
        let topY: CGFloat     // highest notehead in the group
        let stemUp: Bool
        let beamed: Bool      // beamed groups show just "3"; others get a bracket
    }

    /// Runs of consecutive triplet columns, chunked into threes, so each gets a
    /// "3" (beamed) or a bracket + "3" (unbeamed) drawn above it.
    private func tripletGroups(layout: StaffLayout, m: Metrics,
                               beamedIDs: Set<UUID>) -> [TripletGroup] {
        let cols = vm.score.chordGroups.filter { $0.beat < Double(m.beatLimit) }
        var groups: [TripletGroup] = []
        var run: [(beat: Double, notes: [ScoreNote])] = []

        func flush() {
            var i = 0
            while i < run.count {
                let chunk = Array(run[i..<min(i + 3, run.count)])
                let xs = chunk.map { m.musicStartX + CGFloat($0.beat) * m.beatWidth + 16 }
                let voicedYs = chunk.flatMap { $0.notes.filter { !$0.isRest }.map { layout.y(for: $0.pitch) } }
                let topY = voicedYs.min() ?? (layout.topLineY + 2 * layout.lineSpacing)
                let midis = chunk.flatMap { $0.notes.filter { !$0.isRest }.map { Double($0.pitch.midi) } }
                let avg = midis.isEmpty ? 200 : midis.reduce(0, +) / Double(midis.count)
                let ids = Set(chunk.flatMap { $0.notes.map { $0.id } })
                groups.append(TripletGroup(
                    xL: xs.first ?? 0, xR: xs.last ?? 0, topY: topY,
                    stemUp: avg < Double(layout.clef.middleLineMidi),
                    beamed: !ids.isDisjoint(with: beamedIDs)))
                i += 3
            }
            run = []
        }

        for g in cols {
            if g.notes.contains(where: { $0.triplet }) { run.append(g) } else { flush() }
        }
        flush()
        return groups
    }

    private func tripletLayer(_ groups: [TripletGroup]) -> some View {
        Canvas { ctx, _ in
            for g in groups {
                // Sit above the noteheads, clearing stems/beam when they point up.
                let y = g.stemUp ? g.topY - 54 : g.topY - 16
                let xL = g.xL - noteRadius
                let xR = g.xR + noteRadius
                let mid = (xL + xR) / 2

                // The "3", centered.
                let three = Text("3").font(.system(size: 13, weight: .bold, design: .serif)).italic()
                ctx.draw(three, at: CGPoint(x: mid, y: y))

                // Unbeamed groups get a square bracket; beamed ones just the "3".
                if !g.beamed {
                    var p = Path()
                    let tick: CGFloat = 5
                    p.move(to: CGPoint(x: xL, y: y + tick))
                    p.addLine(to: CGPoint(x: xL, y: y))
                    p.addLine(to: CGPoint(x: mid - 8, y: y))
                    p.move(to: CGPoint(x: mid + 8, y: y))
                    p.addLine(to: CGPoint(x: xR, y: y))
                    p.addLine(to: CGPoint(x: xR, y: y + tick))
                    ctx.stroke(p, with: .color(.primary.opacity(0.7)), lineWidth: 1.2)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func beamLayer(_ groups: [BeamGroup], layout: StaffLayout) -> some View {
        Canvas { ctx, _ in
            let reach: CGFloat = 36
            let thick: CGFloat = 4

            func rect(_ a: CGFloat, _ b: CGFloat, _ y: CGFloat) -> Path {
                Path(CGRect(x: min(a, b), y: y - thick / 2,
                            width: abs(b - a), height: thick))
            }

            for grp in groups {
                let up = grp.stemUp
                let cols = grp.columns
                func stemX(_ c: BeamColumn) -> CGFloat { up ? c.x + noteRadius - 1 : c.x - noteRadius + 1 }

                // A single horizontal beam line, beyond the outermost notehead.
                let beamY = up
                    ? (cols.map { $0.topY }.min() ?? 0) - reach
                    : (cols.map { $0.bottomY }.max() ?? 0) + reach

                // Stems from each column's far notehead up/down to the beam.
                for c in cols {
                    let attachY = up ? c.bottomY : c.topY
                    var p = Path()
                    p.move(to: CGPoint(x: stemX(c), y: attachY))
                    p.addLine(to: CGPoint(x: stemX(c), y: beamY))
                    ctx.stroke(p, with: .color(.primary), lineWidth: 1.6)
                }

                // Primary beam spans the whole group.
                ctx.fill(rect(stemX(cols.first!), stemX(cols.last!), beamY),
                         with: .color(.primary))

                // Secondary beam for sixteenths: full segments for runs of ≥2,
                // a short stub for an isolated sixteenth (e.g. dotted-eighth + 16th).
                let secY = beamY + (up ? thick + 2 : -(thick + 2))
                var i = 0
                while i < cols.count {
                    guard cols[i].isSixteenth else { i += 1; continue }
                    var j = i
                    while j + 1 < cols.count && cols[j + 1].isSixteenth { j += 1 }
                    if j > i {
                        ctx.fill(rect(stemX(cols[i]), stemX(cols[j]), secY), with: .color(.primary))
                    } else {
                        let cx = stemX(cols[i])
                        let dir: CGFloat = i > 0 ? -1 : 1   // point toward a neighbor in the group
                        ctx.fill(rect(cx, cx + dir * 11, secY), with: .color(.primary))
                    }
                    i = j + 1
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Note editor popover

private struct NoteEditorPopover: View {
    let note: ScoreNote
    /// 새 디자인: 고른 칸은 먹색 바탕에 흰 글자.
    var ink = false
    private var accent: Color { InkPalette.accent(ink) }
    @ObservedObject var hum: PitchListener
    let keySignature: Int
    let onSung: (Int) -> Void
    let onPick: (NoteDuration) -> Void
    let onAccidental: (Int) -> Void   // semitone nudge: -1 = flat, +1 = sharp
    let onToggleDot: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            // Accidentals — only meaningful for real notes, not rests.
            if !note.isRest {
                accidentalButton("\u{266D}", semitones: -1)   // ♭
                    .accessibilityLabel("반음 내리기")
                Text(note.pitch.displayName)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .frame(minWidth: 34)
                    .accessibilityLabel(note.pitch.accessibilityLabel)
                accidentalButton("\u{266F}", semitones: +1)   // ♯
                    .accessibilityLabel("반음 올리기")
                HumButton(listener: hum, keySignature: keySignature, onPitch: onSung)
                    .frame(width: 44, height: 46)

                Divider().frame(height: 30)
            }

            ForEach(NoteDuration.allCases) { dur in
                Button { onPick(dur) } label: {
                    NoteDurationGlyph(duration: dur)
                        .frame(width: 40, height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(note.duration == dur
                                      ? accent.opacity(0.22) : Color.clear))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(note.duration == dur ? accent : .clear,
                                        lineWidth: 2))
                        .foregroundColor(.primary)
                }
                .accessibilityAddTraits(note.duration == dur ? .isSelected : [])
            }

            // Dot toggle (1.5× length, e.g. dotted quarter = 1.5 beats).
            Button(action: onToggleDot) {
                Text("\u{2022}")
                    .font(.system(size: 34, weight: .black))
                    .frame(width: 36, height: 46)
                    .foregroundColor(note.dotted ? InkPalette.onAccent(ink) : accent)
                    .background(RoundedRectangle(cornerRadius: 10)
                        .fill(note.dotted ? accent : accent.opacity(0.12)))
            }
            .accessibilityLabel("점음표")
            .accessibilityAddTraits(note.dotted ? .isSelected : [])

            Divider().frame(height: 30)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 18))
                    .frame(width: 42, height: 46)
                    .foregroundColor(ink ? InkPalette.ink : .red)
                    .background(RoundedRectangle(cornerRadius: 10).fill((ink ? InkPalette.ink : Color.red).opacity(0.12)))
            }
            .accessibilityLabel("삭제")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.black.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(ink ? 0 : 0.22), radius: 12, y: 5)
    }

    private func accidentalButton(_ symbol: String, semitones: Int) -> some View {
        Button { onAccidental(semitones) } label: {
            Text(symbol)
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 38, height: 46)
                .foregroundColor(accent)
                .background(RoundedRectangle(cornerRadius: 10)
                    .fill(accent.opacity(0.12)))
        }
    }
}

// MARK: - Faint placement preview

private struct GhostPreview: View {
    let pitch: Pitch
    let pitchY: CGFloat
    let landingX: CGFloat
    let leftEdge: CGFloat
    let rightEdge: CGFloat
    let layout: StaffLayout
    let radius: CGFloat
    var ink = false

    var body: some View {
        let accent = InkPalette.accent(ink)
        ZStack {
            // Full-width guide line at the chosen pitch — readable even where
            // the finger covers the staff.
            Path { p in
                p.move(to: CGPoint(x: leftEdge, y: pitchY))
                p.addLine(to: CGPoint(x: rightEdge, y: pitchY))
            }
            .stroke(accent.opacity(0.5),
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))

            // Ledger lines at the landing spot for out-of-staff pitches.
            Canvas { ctx, _ in
                for ly in layout.ledgerLineYs(for: pitch) {
                    var path = Path()
                    path.move(to: CGPoint(x: landingX - radius - 6, y: ly))
                    path.addLine(to: CGPoint(x: landingX + radius + 6, y: ly))
                    ctx.stroke(path, with: .color(accent.opacity(0.6)), lineWidth: 1)
                }
            }

            // Ghost notehead where the note will actually be placed.
            Ellipse()
                .fill(accent.opacity(0.45))
                .overlay(Ellipse().stroke(accent, lineWidth: 1.8))
                .frame(width: radius * 2.4, height: radius * 1.9)
                .rotationEffect(.degrees(-20))
                .position(x: landingX, y: pitchY)

            // Large pitch read-out, anchored at the landing spot (not the finger).
            Text(pitch.label)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Capsule().fill(accent))
                .foregroundColor(InkPalette.onAccent(ink))
                .shadow(color: .black.opacity(ink ? 0 : 0.2), radius: 2, y: 1)
                .position(x: landingX, y: pitchY - 30)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - One note glyph

private struct NoteGlyph: View {
    let note: ScoreNote
    let x: CGFloat
    let layout: StaffLayout
    let radius: CGFloat
    let isSelected: Bool
    let isActive: Bool
    /// The column the next piano key / hummed pitch rewrites.
    var isCursor: Bool = false
    /// The photo reader wasn't sure about this note.
    var isUnsure: Bool = false
    /// True when a beam (drawn separately) already provides this note's stem,
    /// so the glyph must not draw its own stem or flag.
    var beamed: Bool = false
    /// The score's key signature, so accidentals already implied by the key
    /// are left off and only deviations (incl. naturals) are drawn.
    var keySignature: Int = 0
    /// 새 디자인: 주황은 지금 울리는 음뿐. 고른 음 · 확인할 음은 먹색 고리로 알린다.
    var ink = false

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    /// The accidental glyph to draw, reconciled against the key signature:
    /// nil when the note matches the key, else ♯ / ♭ / ♮ as appropriate.
    private var accidentalGlyph: String? {
        let keyAlt = KeySignature(count: keySignature).alteration(forLetter: note.pitch.letterIndex)
        let noteAlt = note.pitch.alteration
        guard noteAlt != keyAlt else { return nil }
        switch noteAlt {
        case 1:  return "\u{266F}"   // ♯
        case -1: return "\u{266D}"   // ♭
        default: return "\u{266E}"   // ♮ (cancels a key sharp/flat)
        }
    }

    var body: some View {
        let y = layout.y(for: note.pitch)

        let midY = layout.topLineY + 2 * layout.lineSpacing

        ZStack {
            // Fixing cursor: a soft band down the staff behind the note.
            if isCursor {
                RoundedRectangle(cornerRadius: radius)
                    .fill(InkPalette.accent(ink).opacity(0.14))
                    .frame(width: radius * 4.4, height: layout.lineSpacing * 7)
                    .position(x: x, y: midY)
            }

            if note.isRest {
                // Drawn directly — the Unicode rest glyphs (U+1D13x) aren't in
                // the system font and would render as empty boxes.
                Canvas { ctx, _ in
                    drawRest(ctx, x: x, midY: midY)
                }
            } else {
                // Ledger lines.
                Canvas { ctx, _ in
                    for ly in layout.ledgerLineYs(for: note.pitch) {
                        var path = Path()
                        path.move(to: CGPoint(x: x - radius - 6, y: ly))
                        path.addLine(to: CGPoint(x: x + radius + 6, y: ly))
                        ctx.stroke(path, with: .color(.primary.opacity(0.6)), lineWidth: 1)
                    }
                }

                // Accidental, reconciled against the key signature (♯ / ♭ / ♮).
                if let acc = accidentalGlyph {
                    Text(acc)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(color)
                        // Flats render with their body low, so lift them a touch
                        // to center on the notehead the way the sharp already does.
                        .position(x: x - radius - 12,
                                  y: acc == "\u{266D}" ? y - 3 : y)
                }

                // Stem (skipped when a beam supplies it).
                let filled = note.duration != .whole
                if filled && !beamed {
                    Path { p in
                        let up = note.pitch.midi < layout.clef.middleLineMidi // below middle line -> stem up
                        if up {
                            p.move(to: CGPoint(x: x + radius - 1, y: y))
                            p.addLine(to: CGPoint(x: x + radius - 1, y: y - 42))
                        } else {
                            p.move(to: CGPoint(x: x - radius + 1, y: y))
                            p.addLine(to: CGPoint(x: x - radius + 1, y: y + 42))
                        }
                    }
                    .stroke(color, lineWidth: 1.6)
                }

                // Notehead.
                Ellipse()
                    .fill(noteheadFilled ? color : .clear)
                    .overlay(Ellipse().stroke(color, lineWidth: 1.8))
                    .frame(width: radius * 2.3, height: radius * 1.8)
                    .rotationEffect(.degrees(-20))
                    .position(x: x, y: y)

                // Flags for eighth / sixteenth (drawn as short strokes off
                // the stem tip — Unicode flag glyphs render inconsistently).
                // Beamed notes get a beam instead of a flag.
                if !beamed, note.duration == .eighth || note.duration == .sixteenth {
                    flagView(y: y)
                }

                // 색 없이 구별: 두 번째 성부부터는 음표 옆에 성부 번호를 단다.
                if differentiateWithoutColor && note.layer > 0 {
                    Text("\(note.layer + 1)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(color)
                        .position(x: x + radius + 7, y: y + 11)
                }
            }

            // Augmentation dot (1.5× length), to the right of the glyph. On a
            // line, it nudges up into the space above the way engravers do.
            if note.dotted {
                let steps = layout.diatonicSteps(from: note.pitch.midi,
                                                 prefersFlat: note.pitch.prefersFlat)
                let dotY = note.isRest
                    ? midY - 4
                    : (steps % 2 == 0 ? y - layout.lineSpacing / 2 : y)
                Circle()
                    .fill(color)
                    .frame(width: 4.4, height: 4.4)
                    .position(x: x + radius + 8, y: dotY)
            }

            // Unsure: a dashed ring asking to be checked (shape, not just color).
            if isUnsure && !(isSelected || isActive) {
                Circle()
                    .stroke(ink ? InkPalette.ink : Color.orange, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                    .frame(width: radius * 3.4, height: radius * 3.4)
                    .position(x: x, y: note.isRest ? midY : y)
            }

            // Selection ring / active highlight.
            if isSelected || isActive {
                Circle()
                    .stroke(isActive ? (ink ? InkPalette.sound : Color.orange) : (ink ? InkPalette.ink : Color.blue),
                            lineWidth: isActive ? 3 : 2)
                    .frame(width: radius * 3.4, height: radius * 3.4)
                    .position(x: x, y: note.isRest ? midY : y)
            }
        }
    }

    /// Draw a rest shape for the note's duration, centered around the middle line.
    private func drawRest(_ ctx: GraphicsContext, x: CGFloat, midY: CGFloat) {
        let s = layout.lineSpacing
        switch note.duration {
        case .whole:
            // Solid bar hanging below the second line from the top.
            let lineY = layout.topLineY + s
            ctx.fill(Path(CGRect(x: x - 8, y: lineY - 6, width: 16, height: 6)),
                     with: .color(color))
        case .half:
            // Solid bar sitting on the middle line.
            ctx.fill(Path(CGRect(x: x - 8, y: midY - 6, width: 16, height: 6)),
                     with: .color(color))
        case .quarter:
            var p = Path()
            let top = midY - 16
            p.move(to: CGPoint(x: x - 4, y: top))
            p.addLine(to: CGPoint(x: x + 4, y: top + 8))
            p.addLine(to: CGPoint(x: x - 4, y: top + 16))
            p.addLine(to: CGPoint(x: x + 5, y: top + 26))
            p.addQuadCurve(to: CGPoint(x: x - 3, y: top + 30),
                           control: CGPoint(x: x + 7, y: top + 30))
            ctx.stroke(p, with: .color(color), lineWidth: 3)
        case .eighth, .sixteenth:
            var stroke = Path()
            let top = midY - 14
            stroke.move(to: CGPoint(x: x + 6, y: top))
            stroke.addLine(to: CGPoint(x: x - 5, y: top + 28))
            ctx.stroke(stroke, with: .color(color), lineWidth: 2)
            let flags = note.duration == .sixteenth ? 2 : 1
            for i in 0..<flags {
                let fy = top + CGFloat(i) * 9
                ctx.fill(Path(ellipseIn: CGRect(x: x + 1, y: fy, width: 6, height: 6)),
                         with: .color(color))
            }
        }
    }

    private var noteheadFilled: Bool {
        switch note.duration {
        case .whole, .half: return false
        default: return true
        }
    }

    private var color: Color {
        if ink { return isActive ? InkPalette.sound : noteLayerColor(note.layer) }
        return isActive ? .orange : (isSelected ? .blue : noteLayerColor(note.layer))
    }

    @ViewBuilder
    private func flagView(y: CGFloat) -> some View {
        let up = note.pitch.midi < layout.clef.middleLineMidi
        let stemX = up ? x + radius - 1 : x - radius + 1
        let tip = up ? y - 42 : y + 42
        let flags = note.duration == .sixteenth ? 2 : 1
        Canvas { ctx, _ in
            for i in 0..<flags {
                let offset = CGFloat(i) * 8 * (up ? 1 : -1)
                var path = Path()
                let startY = tip + offset
                path.move(to: CGPoint(x: stemX, y: startY))
                path.addQuadCurve(
                    to: CGPoint(x: stemX + 10, y: startY + (up ? 14 : -14)),
                    control: CGPoint(x: stemX + 11, y: startY + (up ? 2 : -2)))
                ctx.stroke(path, with: .color(color), lineWidth: 2)
            }
        }
    }
}
