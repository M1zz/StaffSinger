//
//  InkEditor.swift
//  StaffSinger
//
//  새 디자인 "흰 종이와 먹색 음표, 지금 울리는 음만 주황".
//  설정 ▸ 앞으로 만들 기능의 '새 디자인' 스위치(design.new)를 켰을 때만 보인다. 꺼져 있으면 ContentView 의 지금 화면 그대로다.
//
//  - 위: "듣기"(주 단추) · 악보 설정 한 칸(템포 · 박자표 · 조표) · 넣는 방법(건반 / 오선 / 말하기) · 더 보기
//  - 아래: 음 길이 다섯 + 쉼표 + 점 · 셋잇단 + 하나 지우기, 건반
//  - 듣는 동안: 넣는 도구를 감추고 악보와 박 표시만
//
//  모두에게 낼 때: ContentView 의 옛 topBar · keyboardArea · editorPanel 과 `newDesign` 갈래를 지운다.
//

import SwiftUI
import UIKit
import LeeoKit

// MARK: - 색

/// 인쇄 악보와 건반처럼 흑백. 주황(`sound`)은 지금 울리는 것에만 쓴다.
enum InkPalette {
    /// 오선 · 음표 · 글자 · 고른 칸. 다크에서는 흰색.
    static let ink = Color("Ink")
    /// 바탕. 고른 칸 위의 글자.
    static let paper = Color("Paper")
    /// 보조 글자 (마디 · 박 안내).
    static let soft = Color("InkSoft")
    /// 가는 줄, 아직 울리지 않은 박.
    static let hairline = Color("Hairline")
    /// 지금 울리는 음표 · 지금 박 (글자가 아닌 곳).
    static let sound = Color("Sound")
    /// "듣기" 단추 바탕과 그 위 글자.
    static let soundButton = Color("SoundButton")
    static let onSoundButton = Color("OnSoundButton")
    /// 시스템 컨트롤(링크 · 스위치 · 슬라이더)의 틴트. 다크에서는 흰 손잡이가 보이도록 회색.
    static let tint = Color("InkTint")

    /// 두 화면이 같이 쓰는 뷰에서: 새 디자인이면 먹색, 아니면 앱 색.
    static func accent(_ new: Bool) -> Color { new ? ink : .accentColor }
    static func onAccent(_ new: Bool) -> Color { new ? paper : .white }
}

// MARK: - 화면

struct InkEditor: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    @ObservedObject var hum: PitchListener
    @Binding var showKeyboard: Bool
    @Binding var keyboardStartOctave: Int
    @Binding var showScoreSettings: Bool
    /// 받아쓰기 시트가 떠 있나 ("말하기" 칸이 골라진 것으로 보인다).
    let dictationOpen: Bool
    let onDictation: () -> Void
    let onPhoto: () -> Void
    let onSettings: () -> Void

    @Environment(\.foldLayout) private var fold
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Entry: Hashable { case keys, staff, speak }

    /// 한 줄에 다 서도록 글자 크기는 여기서 멈춘다 (가로 화면은 높이가 낮다).
    private static let maxType = DynamicTypeSize.xxxLarge
    private static let corner: CGFloat = 5

    /// 아래 도구가 차지하는 높이. 악보가 그만큼 올라간다.
    private var toolsHeight: CGFloat {
        if audio.isPlaying { return 44 }
        return showKeyboard ? 196 : 58
    }

    var body: some View {
        ZStack {
            // 펼친 화면에서는 악보가 결과 쪽 판에 따로 선다 (ContentView).
            if !fold.isUnfolded {
                StaffView(vm: vm, audio: audio, hum: hum, showsCursor: showKeyboard)
                    .padding(.top, 30)   // 위 줄의 단추가 오선 첫 줄에 닿지 않게
                    .padding(.bottom, toolsHeight)
            }

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if let pitch = vm.liveReadout { readout(pitch) }
                if audio.isPlaying {
                    BeatBar(audio: audio, score: vm.score)
                } else {
                    tools
                }
            }
            // 도구만 부드럽게 바뀐다. 악보는 줄기와 머리를 따로 그려서, 자리를 움직이며 바꾸면 잠깐 어긋나 보인다.
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: audio.isPlaying)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: showKeyboard)
        }
    }

    // MARK: 위 줄

    private var topBar: some View {
        HStack(spacing: 10) {
            listenButton
            scoreButton
            if audio.isPlaying {
                Spacer(minLength: 0)
                PlayPosition(audio: audio, score: vm.score)
            } else {
                if !vm.unsureIDs.isEmpty { reviewChip }
                Spacer(minLength: 0)
                entryPicker
                moreMenu
                settingsButton
            }
        }
        .dynamicTypeSize(...Self.maxType)
        .padding(.horizontal, 16)
        // iPad 는 왼쪽 위에 시각 · 날짜가 있다. 왼쪽에서 시작하는 이 줄이 그것과 겹치지 않게 내린다.
        .padding(.top, UIDevice.current.userInterfaceIdiom == .pad ? 30 : 8)
    }

    /// 이 앱의 주 단추. 소리를 내므로 주황이고, 울리는 동안에는 같은 자리의 테두리 단추 "멈추기".
    private var listenButton: some View {
        Button {
            if audio.isPlaying { vm.stop() } else { vm.play() }
        } label: {
            Label(audio.isPlaying ? "멈추기" : "듣기",
                  systemImage: audio.isPlaying ? "stop.fill" : "play.fill")
                .font(.subheadline.weight(.heavy))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .foregroundStyle(audio.isPlaying ? InkPalette.ink : InkPalette.onSoundButton)
                .background(audio.isPlaying ? InkPalette.paper : InkPalette.soundButton,
                            in: RoundedRectangle(cornerRadius: Self.corner))
                .overlay(RoundedRectangle(cornerRadius: Self.corner)
                    .strokeBorder(audio.isPlaying ? InkPalette.ink : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    /// 지금 템포 · 박자표 · 조표가 적힌 한 칸. 누르면 바꾼다.
    private var scoreButton: some View {
        let key = vm.score.keySignature
        let keyName = key == 0 ? String(localized: "다장조")
            : "\(KeySignature(count: key).tonic) \(KeySignature(count: key).shortLabel)"
        return Button { showScoreSettings = true } label: {
            Text(verbatim: "\u{2669}=\(Int(vm.score.tempo)) · \(vm.score.beatsPerMeasure)/\(vm.score.beatUnit) · \(keyName)")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .foregroundStyle(InkPalette.ink)
                .background(InkPalette.paper, in: RoundedRectangle(cornerRadius: Self.corner))
                .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(InkPalette.ink, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(audio.isPlaying)
        .accessibilityLabel("악보 설정")
        .accessibilityValue(Text(verbatim: "\(Int(vm.score.tempo)) BPM, \(vm.score.beatsPerMeasure)/\(vm.score.beatUnit), \(KeySignature(count: key).label)"))
        .popover(isPresented: $showScoreSettings) {
            ScoreSettingsPopover(vm: vm, audio: audio)
                .presentationCompactAdaptation(.popover)
        }
    }

    /// 넣는 방법 셋. "말하기"는 받아쓰기 시트를 열고, 닫히면 앞서 고른 칸으로 돌아온다.
    private var entryPicker: some View {
        Picker("음표 도구", selection: Binding<Entry>(
            get: { dictationOpen ? .speak : (showKeyboard ? .keys : .staff) },
            set: { entry in
                switch entry {
                case .keys:
                    showKeyboard = true
                    vm.dropCursor()
                case .staff: showKeyboard = false
                case .speak: onDictation()
                }
            })) {
            Text("건반").tag(Entry.keys)
            Text("오선").tag(Entry.staff)
            Text("말하기").tag(Entry.speak)
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }

    /// 자주 쓰지 않는 것들. 기능은 지우지 않고 여기로 옮겼다.
    private var moreMenu: some View {
        Menu {
            Button("되돌리기", systemImage: "arrow.uturn.backward") { vm.undo() }
                .disabled(!vm.canUndo)
            Button("악보 사진", systemImage: "camera.viewfinder", action: onPhoto)

            Section {
                Picker(selection: Binding(get: { vm.score.clef }, set: { vm.setClef($0) })) {
                    ForEach(Clef.allCases) { Text($0.displayName).tag($0) }
                } label: {
                    Label("음자리표", systemImage: "music.quarternote.3")
                }
                .pickerStyle(.menu)
                Picker(selection: $vm.activeLayer) {
                    ForEach(0..<ScoreViewModel.layerCount, id: \.self) { Text("성부 \($0 + 1)").tag($0) }
                } label: {
                    Label("성부 \(vm.activeLayer + 1)", systemImage: "square.stack")
                }
                .pickerStyle(.menu)
                Toggle(isOn: $vm.chordMode) { Label("화음", systemImage: "square.stack.3d.up") }
            }

            // 고른 음이 있을 때만: 옮기고 지운다.
            if let id = vm.selectedNoteID {
                Section {
                    Button("반음 올리기", systemImage: "arrow.up") { vm.changePitch(of: id, semitones: 1) }
                    Button("반음 내리기", systemImage: "arrow.down") { vm.changePitch(of: id, semitones: -1) }
                    Button("한 옥타브 올리기", systemImage: "arrow.up.to.line") { vm.changePitch(of: id, semitones: 12) }
                    Button("한 옥타브 내리기", systemImage: "arrow.down.to.line") { vm.changePitch(of: id, semitones: -12) }
                    Button("삭제", systemImage: "trash", role: .destructive) { vm.deleteSelected() }
                }
            }

        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .foregroundStyle(InkPalette.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("더 보기")
    }

    /// 설정은 늘 보이는 자리에 둔다. Pro · 구매 복원이 이 안에 있어 한 번에 닿아야 한다.
    private var settingsButton: some View {
        Button(action: onSettings) {
            Image(systemName: "gearshape")
                .font(.title3.weight(.semibold))
                .foregroundStyle(InkPalette.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("설정")
    }

    /// 사진에서 읽은 음 가운데 확인이 필요한 것. 누르면 다음 음으로 가고, 그 음 위에서는 "맞아요".
    private var reviewChip: some View {
        let count = vm.unsureIDs.count
        let onUnsure = vm.cursorID.map { vm.unsureIDs.contains($0) } ?? false
        return Button {
            if onUnsure { vm.confirmCursor() } else { vm.reviewNext() }
        } label: {
            Label(onUnsure ? String(localized: "맞아요") : String(localized: "확인할 음 \(count)개", locale: .app),
                  systemImage: onUnsure ? "checkmark" : "questionmark.circle")
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .foregroundStyle(InkPalette.ink)
                .overlay(RoundedRectangle(cornerRadius: Self.corner)
                    .strokeBorder(InkPalette.ink, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
        }
        .buttonStyle(.plain)
        .accessibilityValue(onUnsure ? String(localized: "확인할 음 \(count)개", locale: .app) : "")
    }

    // MARK: 아래 도구

    private var tools: some View {
        VStack(spacing: 0) {
            Rectangle().fill(InkPalette.hairline).frame(height: 1)
            ViewThatFits(in: .horizontal) {
                lengthStrip(deleteTitle: true)
                lengthStrip(deleteTitle: false)
                ScrollView(.horizontal, showsIndicators: false) { lengthStrip(deleteTitle: false) }
            }
            if showKeyboard {
                PianoKeyboard(startOctave: $keyboardStartOctave) { p in
                    // 건반을 누르는 것은 "음"이라는 뜻이다. 켜 둔 쉼표가 다음 오선 터치를 기다리지 않게 한다.
                    vm.restMode = false
                    vm.addNote(pitch: p.isAccidental ? p : vm.keyed(p))
                }
            }
        }
        .background(InkPalette.paper.ignoresSafeArea(edges: .bottom))
        // 빈 틈을 누른 것이 뒤의 악보로 떨어져 음표가 찍히지 않게 한다.
        .contentShape(Rectangle())
        .onTapGesture { }
        .dynamicTypeSize(...Self.maxType)
    }

    /// 자주 쓰는 다섯 길이 + 쉼표 + 점 · 셋잇단 + 흥얼거리기 + 하나 지우기.
    private func lengthStrip(deleteTitle: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(NoteDuration.allCases) { dur in
                let on = !vm.restMode && vm.selectedDuration == dur
                Button {
                    if vm.restMode {
                        // 쉼표를 켠 동안에는 길이 칸이 그 길이의 쉼표를 바로 넣는다 (한 번 넣고 음표로 돌아온다).
                        if vm.addRest(duration: dur) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                        vm.restMode = false
                    } else {
                        vm.selectedDuration = dur
                        if let id = vm.selectedNoteID { vm.changeDuration(of: id, to: dur) }
                    }
                } label: {
                    Group {
                        if vm.restMode {
                            RestGlyph(duration: dur, color: InkPalette.ink)
                        } else {
                            NoteDurationGlyph(duration: dur, color: on ? InkPalette.paper : InkPalette.ink)
                        }
                    }
                    .frame(width: 44, height: 40)
                    .background(on ? InkPalette.ink : .clear, in: RoundedRectangle(cornerRadius: Self.corner))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }

            Rectangle().fill(InkPalette.hairline).frame(width: 1, height: 22).padding(.horizontal, 4)

            Button { vm.restMode.toggle() } label: { textChip(Text("쉼표"), on: vm.restMode) }
                .buttonStyle(.plain)
                .accessibilityLabel("쉼표 모드")
                .accessibilityAddTraits(vm.restMode ? .isSelected : [])

            Menu {
                Toggle("점음표", isOn: Binding(
                    get: { vm.selectedDotted },
                    set: {
                        vm.selectedDotted = $0
                        if let id = vm.selectedNoteID { vm.setDotted(of: id, $0) }
                    }))
                Toggle("셋잇단음표", isOn: $vm.tripletMode)
            } label: {
                textChip(Text("점 · 셋잇단"), on: vm.selectedDotted || vm.tripletMode)
            }

            // 화음을 켜 두었으면 여기 보인다. 누르면 끈다 (켜는 곳은 더 보기).
            if vm.chordMode {
                Button { vm.chordMode = false } label: { textChip(Text("화음"), on: true) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(.isSelected)
            }

            // 누른 채 흥얼거리면 건반을 누른 것처럼 들어간다.
            HumButton(listener: hum, keySignature: vm.score.keySignature) { midi in
                vm.restMode = false
                vm.addSung(midi: midi)
            }
            .frame(width: 44, height: 40)

            Spacer(minLength: 8)

            Button {
                guard vm.deleteLast() else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Group {
                    if deleteTitle {
                        Label("하나 지우기", systemImage: "delete.left")
                    } else {
                        Image(systemName: "delete.left")
                    }
                }
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .foregroundStyle(InkPalette.ink)
                .padding(.horizontal, 8)
                .frame(minWidth: 44, minHeight: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!vm.canDeleteLast)
            .opacity(vm.canDeleteLast ? 1 : 0.35)
            .accessibilityLabel("마지막 음 지우기")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
    }

    /// 글자가 적힌 칸: 테두리, 켜지면 먹색 바탕에 흰 글자.
    private func textChip(_ text: Text, on: Bool) -> some View {
        text
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(minHeight: 40)
            .foregroundStyle(on ? InkPalette.paper : InkPalette.ink)
            .background(on ? InkPalette.ink : .clear, in: RoundedRectangle(cornerRadius: Self.corner))
            .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(InkPalette.ink, lineWidth: 1.5))
            .contentShape(Rectangle())
    }

    /// 오선을 누르고 있는 동안: 손에 가려도 지금 어느 음인지 크게 보인다.
    private func readout(_ pitch: Pitch) -> some View {
        Text(pitch.label)
            .font(.system(size: 40, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(InkPalette.ink)
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .background(InkPalette.paper, in: RoundedRectangle(cornerRadius: Self.corner))
            .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(InkPalette.ink, lineWidth: 1.5))
            .padding(.bottom, 12)
            .allowsHitTesting(false)
    }
}

// MARK: - 듣는 동안

/// 지금 박의 자리: 몇째 마디 몇째 박인가, 한 마디에 박이 몇인가.
private struct BeatPlace {
    let countIn: Bool
    let measure: Int
    let beat: Int
    let beatsShown: Int

    init(pulse: AudioEngine.Pulse, score: Score, at date: Date) {
        // 마지막 음이 끝나는 순간에도 악보 밖 마디를 가리키지 않게 한다.
        let last = max(0, Int((score.totalBeats - 0.001).rounded(.up)) - 1)
        let n = pulse.countIn ? pulse.beat(at: date) : min(pulse.beat(at: date), last)
        let perMeasure = max(1, score.quarterBeatsPerMeasure)
        countIn = pulse.countIn
        if pulse.countIn {
            beatsShown = max(1, score.beatsPerMeasure)
            measure = 0
            beat = min(n, beatsShown - 1)
        } else {
            beatsShown = max(1, Int(perMeasure.rounded(.up)))
            measure = Int(Double(n) / perMeasure)
            beat = min(Int(Double(n).truncatingRemainder(dividingBy: perMeasure)), beatsShown - 1)
        }
    }
}

/// "2마디 1박". 색을 보지 않아도 어디를 듣고 있는지 글로 안다.
private struct PlayPosition: View {
    @ObservedObject var audio: AudioEngine
    let score: Score

    var body: some View {
        if let pulse = audio.pulse {
            TimelineView(.periodic(from: pulse.start, by: pulse.secondsPerBeat)) { context in
                let place = BeatPlace(pulse: pulse, score: score, at: context.date)
                Text(place.countIn
                     ? String(localized: "준비")
                     : String(localized: "\(place.measure + 1)마디 \(place.beat + 1)박", locale: .app))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(InkPalette.soft)
            }
        }
    }
}

/// 메트로놈 박 표시. 지금 박만 주황이다.
private struct BeatBar: View {
    @ObservedObject var audio: AudioEngine
    let score: Score

    var body: some View {
        HStack(spacing: 8) {
            if let pulse = audio.pulse {
                TimelineView(.periodic(from: pulse.start, by: pulse.secondsPerBeat)) { context in
                    let place = BeatPlace(pulse: pulse, score: score, at: context.date)
                    HStack(spacing: 6) {
                        ForEach(0..<place.beatsShown, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(i == place.beat ? InkPalette.sound : InkPalette.hairline)
                                .frame(height: 8)
                        }
                    }
                }
            }
            Text("메트로놈")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(InkPalette.soft)
        }
        // 박은 왼쪽에서 오른쪽으로 흐른다 (악보와 같다).
        .environment(\.layoutDirection, .leftToRight)
        .padding(.horizontal, 16)
        .frame(height: 44)
        .accessibilityHidden(true)   // 같은 내용을 위의 "N마디 N박" 글이 읽어 준다
    }
}

// MARK: - 악보 설정 한 칸

/// 템포 · 박자표 · 조표와 재생 도우미. 설정 안의 같은 항목과 같은 값을 바꾼다.
struct ScoreSettingsPopover: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine

    private let signatures: [(Int, Int)] = [(4, 4), (3, 4), (2, 4), (6, 8), (2, 2), (3, 8)]

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Text("템포")
                    Text("\(Int(vm.score.tempo)) BPM")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 72, alignment: .trailing)
                    Slider(value: Binding(get: { vm.score.tempo }, set: { vm.setTempo($0) }),
                           in: 40...200, step: 1)
                        .accessibilityLabel("템포")
                }
                Picker("박자표", selection: Binding(
                    get: { "\(vm.score.beatsPerMeasure)/\(vm.score.beatUnit)" },
                    set: { picked in
                        let parts = picked.split(separator: "/").compactMap { Int($0) }
                        if parts.count == 2 { vm.setTimeSignature(beats: parts[0], unit: parts[1]) }
                    })) {
                    ForEach(signatures, id: \.0.hashValue) { sig in
                        Text(verbatim: "\(sig.0)/\(sig.1)").tag("\(sig.0)/\(sig.1)")
                    }
                }
                Picker("조표", selection: Binding(
                    get: { vm.score.keySignature },
                    set: { vm.setKeySignature($0) })) {
                    ForEach(Array((-7...7).reversed()), id: \.self) { count in
                        Text(KeySignature(count: count).label).tag(count)
                    }
                }
                Toggle("메트로놈 (박자 클릭)", isOn: $audio.metronomeEnabled)
                Toggle("카운트인 (시작 전 한 마디)", isOn: $audio.countInEnabled)
            }
        }
        .frame(minWidth: 380, idealWidth: 400, minHeight: 300, idealHeight: 320)
    }
}
