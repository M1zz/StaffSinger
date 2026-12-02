//
//  OnboardingView.swift
//  StaffSinger
//
//  처음 연 사람에게 세 단계로 앱의 핵심을 직접 해 보게 한다.
//  1) 주로 보는 음자리표 고르기 → 2) 오선을 눌러 음표 세 개 찍기 → 3) 들어 보고 시작.
//  편집 화면과 같은 악보 · 소리 엔진을 쓰므로, 여기서 찍은 음이 그대로 첫 악보가 된다.
//

import SwiftUI

struct OnboardingView: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    @ObservedObject var hum: PitchListener
    /// true = 끝까지 감, false = 건너뜀.
    let onFinish: (_ completed: Bool) -> Void

    @State private var step = 0
    /// VoiceOver 로는 오선을 누를 수 없어(앱 전체와 같이) 건반으로 음을 넣는다.
    @State private var keyboardOctave = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private let stepCount = 3
    private let notesToPlace = 3
    private var placed: Int { vm.score.notes.filter { !$0.isRest }.count }

    var body: some View {
        VStack(spacing: 0) {
            header
            switch step {
            case 0: clefStep
            case 1: placeStep
            default: listenStep
            }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        .onDisappear { vm.stop() }
    }

    // MARK: - Header (단계 점 · 건너뛰기)

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? Color.accentColor : Color(.systemGray4))
                        .frame(width: i == step ? 22 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(stepCount)단계 중 \(step + 1)단계"))
            Spacer()
            if step < stepCount - 1 {
                Button("건너뛰기") { onFinish(false) }
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 44)
        .padding(.top, 8)
    }

    // MARK: - 1. 음자리표

    private var clefStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                title("주로 어떤 악보를 보세요?")
                caption("새 악보가 그 음자리표로 열려요. 악보의 음자리표를 누르면 언제든 바꿀 수 있어요.")
                VStack(spacing: 10) {
                    ForEach(Clef.allCases) { c in
                        Button {
                            vm.setClef(c)
                            keyboardOctave = c == .bass ? 2 : (c == .alto ? 3 : 4)
                            go(to: 1)
                        } label: {
                            Text(c.displayName)
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 8)
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 2. 음표 찍기

    private var placeStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    title("오선을 눌러 음표를 찍어 보세요")
                    caption(voiceOver
                            ? "건반을 누르면 그 음이 악보에 적히고 바로 소리가 나요. 세 개만 적어 볼까요?"
                            : "누른 높이의 소리가 바로 나요. 손가락을 위아래로 옮기면 음도 따라 바뀌어요. 세 개만 찍어 볼까요?")
                    Text(verbatim: "\(min(placed, notesToPlace)) / \(notesToPlace)")
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .foregroundStyle(placed >= notesToPlace ? Color.accentColor : .secondary)
                        .accessibilityHidden(true)
                }
                .padding(24)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            staff
            if voiceOver {
                PianoKeyboard(startOctave: $keyboardOctave) { p in
                    vm.addNote(pitch: p.isAccidental ? p : vm.keyed(p))
                }
            }
            primaryButton("다음", enabled: placed >= notesToPlace) { go(to: 2) }
        }
    }

    // MARK: - 3. 들어 보기 · 시작

    private var listenStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    title("이제 들어 보세요")
                    caption("찍은 음이 박자에 맞춰 소리 나요. 이 악보에 이어서 써도 되고, 빈 악보로 새로 시작해도 돼요.")
                }
                .padding(24)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            staff
            Button {
                audio.isPlaying ? vm.stop() : vm.play()
            } label: {
                Image(systemName: audio.isPlaying ? "stop.fill" : "play.fill")
                    .font(.title)
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(audio.isPlaying ? Color.red : Color.accentColor, in: Circle())
            }
            .accessibilityLabel(audio.isPlaying ? Text("정지") : Text("재생"))
            .padding(.vertical, 12)
            primaryButton("이 악보로 시작", enabled: true) { onFinish(true) }
            Button("빈 악보로 시작") {
                vm.stop()
                vm.clearAll()
                onFinish(true)
            }
            .padding(.bottom, 16)
        }
    }

    // MARK: - Pieces

    /// 편집 화면과 같은 오선. 누르면 음이 찍히고 소리가 난다.
    private var staff: some View {
        StaffView(vm: vm, audio: audio, hum: hum)
            .frame(height: 230)
            .frame(maxWidth: 900)
    }

    private func title(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.title.bold())
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func caption(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.body)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func primaryButton(_ key: LocalizedStringKey, enabled: Bool,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key)
                .font(.headline)
                .frame(maxWidth: 520, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .disabled(!enabled)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    private func go(to next: Int) {
        vm.stop()
        if reduceMotion {
            step = next
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { step = next }
        }
    }
}
