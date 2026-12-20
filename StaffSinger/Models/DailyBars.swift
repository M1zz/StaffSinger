import AppIntents
import Foundation

/// 홈 화면 위젯이 날마다 내는 두 마디 (4/4, 다장조, 높은음자리표). 날짜만으로 정해지므로 앱과 위젯이 주고받을 것이 없다.
struct DailyBars: Equatable {
    struct Note: Equatable {
        /// 가운데 도(C4)에서 흰건반으로 몇 칸 위인가. 0 = 도 … 8 = 레(D5).
        let step: Int
        /// 시작 박 (0…7)과 길이 (1 = 4분음표, 2 = 2분음표).
        let beat: Int
        let length: Int
        var midi: Int { 60 + step / 7 * 12 + [0, 2, 4, 5, 7, 9, 11][step % 7] }
    }

    let day: Int
    let notes: [Note]

    init(day: Int) {
        self.day = day
        var seed = UInt64(bitPattern: Int64(day)) &* 0x9E37_79B9_7F4A_7C15
        func pick(_ count: Int) -> Int {
            seed ^= seed >> 12; seed ^= seed << 25; seed ^= seed >> 27
            return Int((seed &* 0x2545_F491_4F6C_DD1D) >> 33) % count
        }
        // 첫 마디는 네 리듬 중 하나, 둘째 마디는 늘 2분음표로 끝난다.
        let rhythms = [[1, 1, 1, 1], [2, 1, 1], [1, 1, 2], [2, 2]]
        let lengths = rhythms[pick(rhythms.count)] + [1, 1, 2]
        var step = [0, 2, 4][pick(3)], beat = 0, out: [Note] = []
        for (i, length) in lengths.enumerated() {
            if i == lengths.count - 1 {
                step = out.last!.step >= 4 ? 7 : 0          // 도에서 끝나야 노래처럼 들린다
                if step == out.last!.step { step = 4 }
            } else if i > 0 {
                let moves = [-2, -1, -1, 1, 1, 2]           // 한 칸이나 세 칸 안에서만 움직인다
                let next = step + moves[pick(moves.count)]
                step = (0...8).contains(next) ? next : step + (next < 0 ? 1 : -1)
            }
            out.append(Note(step: step, beat: beat, length: length))
            beat += length
        }
        notes = out
    }

    static func on(_ date: Date, calendar: Calendar = .current) -> DailyBars {
        // era 로 세면 옛 시간대 차이 때문에 자정 직후가 어제로 나온다 — 2001년 첫날부터 센다.
        DailyBars(day: calendar.dateComponents([.day], from: calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: 0)),
                                              to: calendar.startOfDay(for: date)).day ?? 0)
    }
}

/// 위젯의 재생 단추. 소리를 내는 동작이라 시스템이 앱 쪽에서 돌린다 — 앱 화면은 열리지 않는다.
struct PlayDailyBarsIntent: AudioPlaybackIntent {
    static let title = LocalizedStringResource("재생")
    static let isDiscoverable = false
    /// 앱이 켜질 때 채운다 (→ StaffSingerApp). 위젯 쪽에서는 비어 있다.
    @MainActor static var play: (DailyBars) async -> Void = { _ in }

    @Parameter(title: "day") var day: Int

    init() {}
    init(_ bars: DailyBars) { day = bars.day }

    func perform() async throws -> some IntentResult {
        await Self.play(DailyBars(day: day))
        return .result()
    }
}
