//
//  TransportBar.swift
//  StaffSinger
//
//  Top bar: the big play/stop button plus the controls that matter for
//  the "hear the rhythm correctly" use-case — tempo, time signature,
//  metronome and count-in.
//

import SwiftUI
import LeeoKit

struct TransportBar: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    @State private var showSettings = false

    var body: some View {
        HStack(spacing: 14) {
            Button {
                if audio.isPlaying { vm.stop() } else { vm.play() }
            } label: {
                Image(systemName: audio.isPlaying ? "stop.fill" : "play.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .background(audio.isPlaying ? Color.red : Color.green)
                    .foregroundColor(.white)
                    .clipShape(Circle())
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(vm.score.title)
                    .font(.headline).lineLimit(1)
                Text("\(Int(vm.score.tempo)) BPM · \(vm.score.beatsPerMeasure)/\(vm.score.beatUnit)")
                    .font(.caption).foregroundColor(.secondary)
            }

            Spacer()

            // Quick metronome toggle.
            Button { audio.metronomeEnabled.toggle() } label: {
                Image(systemName: "metronome")
                    .font(.title3)
                    .foregroundColor(audio.metronomeEnabled ? .accentColor : .secondary)
                    .frame(width: 40, height: 40)
            }

            Button { showSettings = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.title3)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .sheet(isPresented: $showSettings) {
            SettingsSheet(vm: vm, audio: audio)
        }
    }
}

struct SettingsSheet: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SettingsForm(vm: vm, audio: audio)
                .navigationTitle("설정")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("완료", systemImage: "checkmark") { dismiss() }
                    }
                }
        }
    }
}

// MARK: - Settings side panel (palette)

/// A slim settings palette that slides in from one edge, leaving the staff
/// visible instead of covering it. The side can flip to the left for
/// left-handed use.
struct SettingsSidePanel: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine
    @Binding var onLeft: Bool
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Header: title, left/right side flip, and close.
            HStack(spacing: 12) {
                Text("설정").font(.headline)
                Spacer(minLength: 0)
                Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { onLeft.toggle() } } label: {
                    Image(systemName: onLeft
                          ? "rectangle.righthalf.inset.filled"
                          : "rectangle.lefthalf.inset.filled")
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .environment(\.layoutDirection, .leftToRight)   // 그림은 실제 왼쪽 · 오른쪽을 가리킨다
                }
                .accessibilityLabel(onLeft ? String(localized: "오른쪽에 표시") : String(localized: "왼쪽에 표시"))

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.secondary)
                }
                .accessibilityLabel("닫기")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Divider()

            // The rows that lead somewhere (support the developer, feedback…)
            // are navigation links: without a stack around them they are dead
            // and grey. The panel has its own header, so the root bar is hidden.
            NavigationStack {
                SettingsForm(vm: vm, audio: audio)
                    .scrollContentBackground(.hidden)   // let the panel material show
                    .toolbar(.hidden, for: .navigationBar)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
    }
}

// MARK: - Settings form (shared by the sheet & the side panel)

struct SettingsForm: View {
    @ObservedObject var vm: ScoreViewModel
    @ObservedObject var audio: AudioEngine

    private let signatures: [(Int, Int)] = [(4,4),(3,4),(2,4),(6,8),(2,2),(3,8)]
    @State private var showRoadmap = false
    @Environment(\.openURL) private var openURL

    /// 이 악보의 빠르기 · 박자로 낫마템포(메트로놈 앱)를 연다. 없으면 App Store 로.
    /// 초견의 박은 4분음표라 그대로 넘기고, 한 마디가 4분음표로 딱 떨어질 때만 박자도 넘긴다.
    private func practiceInNotMyTempo() {
        var link = "com.leeo.handsfreemetronome://handoff/tempo?bpm=\(Int(vm.score.tempo))"
        let beats = vm.score.quarterBeatsPerMeasure
        if beats == beats.rounded() { link += "&beats=\(Int(beats))" }
        guard let url = URL(string: link),
              let store = URL(string: "https://apps.apple.com/app/id6781537149") else { return }
        openURL(url) { opened in
            if !opened { openURL(store) }
        }
    }

    var body: some View {
            Form {
                // 맨 위: 요금제와 응원. 초견 Pro(인앱 결제) · 응원 · 선물 · 구매 복원. 설정을 열면 바로 보인다.
                ProSettingsSection {
                    LeeoTipJarLink<StaffSingerSpec>(tipJar: StaffSingerTip.tipJar)
                    if let first = ProAccess.shared.store.gifts.first, let last = ProAccess.shared.store.gifts.last {
                        GiftLink(first: first, last: last, gifts: ProAccess.shared.store.gifts)
                    }
                }

                Section("템포") {
                    HStack {
                        Text("\(Int(vm.score.tempo)) BPM")
                            .monospacedDigit().frame(width: 90, alignment: .leading)
                        Slider(value: Binding(
                            get: { vm.score.tempo },
                            set: { vm.setTempo($0) }), in: 40...200, step: 1)
                    }
                }

                Section("박자표") {
                    Picker("박자", selection: Binding(
                        get: { "\(vm.score.beatsPerMeasure)/\(vm.score.beatUnit)" },
                        set: { sel in
                            let parts = sel.split(separator: "/")
                            if parts.count == 2,
                               let b = Int(parts[0]), let u = Int(parts[1]) {
                                vm.setTimeSignature(beats: b, unit: u)
                            }
                        })) {
                        ForEach(signatures, id: \.0.hashValue) { sig in
                            Text("\(sig.0)/\(sig.1)").tag("\(sig.0)/\(sig.1)")
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("음자리표") {
                    Picker("음자리표", selection: Binding(
                        get: { vm.score.clef },
                        set: { vm.setClef($0) })) {
                        ForEach(Clef.allCases) { c in
                            Text(c.displayName).tag(c)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Picker("조표", selection: Binding(
                        get: { vm.score.keySignature },
                        set: { vm.setKeySignature($0) })) {
                        // Flats (♭7…♭1), C major, then sharps (♯1…♯7).
                        ForEach(Array((-7...7).reversed()), id: \.self) { c in
                            Text(KeySignature(count: c).label).tag(c)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("재생 도우미") {
                    Toggle("메트로놈 (박자 클릭)", isOn: $audio.metronomeEnabled)
                    Toggle("카운트인 (시작 전 한 마디)", isOn: $audio.countInEnabled)
                    Button("낫마템포에서 이 빠르기로 연습", systemImage: "arrow.up.forward.app") {
                        practiceInNotMyTempo()
                    }
                }

                Section("악보 제목") {
                    TextField("제목", text: $vm.score.title)
                }

                Section {
                    Button(role: .destructive) {
                        vm.clearAll()
                    } label: {
                        Label("전체 지우기", systemImage: "trash")
                    }
                }

                Section {
                    LeeoSupportSection<StaffSingerSpec>()
                } header: {
                    Text("지원")
                }

                Section {
                    Button {
                        showRoadmap = true
                    } label: {
                        Label(LeeoRoadmapText.entry, systemImage: "calendar")
                    }
                    LeeoShareAppLink<StaffSingerSpec>()
                }
            }
            .sheet(isPresented: $showRoadmap) { RoadmapScreen() }
    }
}

// MARK: - 선물하기

/// 설정 ▸ Pro 선물하기. 들어가면 기간(1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 문구는 모두 LeeoKit 카탈로그(`LeeoGiftText`)에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<StaffSingerSpec>(gifts: senders, showsRedeemLink: false,
                                                    onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<StaffSingerSpec>(initialType: .bug,
                                                              extraInfo: gifts.flatMap(\.supportLines),
                                                              initialCategory: .purchase)
                        }
                    }
            } label: {
                Label(LeeoGiftText.sendEntry, systemImage: "gift")
            }
        }
    }
}
