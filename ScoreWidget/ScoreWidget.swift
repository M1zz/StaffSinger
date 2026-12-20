//
//  ScoreWidget.swift
//
//  홈 화면: 오늘의 두 마디. 머릿속으로 불러 보고 재생을 눌러 맞춰 본다. 앱을 열지 않고 소리가 난다. 무료.
//

import AppIntents
import SwiftUI
import WidgetKit

struct ScoreEntry: TimelineEntry {
    let date: Date
    var bars: DailyBars { .on(date) }
}

struct ScoreProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScoreEntry { ScoreEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (ScoreEntry) -> Void) { completion(ScoreEntry(date: .now)) }

    /// 자정마다 새 두 마디.
    func getTimeline(in context: Context, completion: @escaping (Timeline<ScoreEntry>) -> Void) {
        let calendar = Calendar.current, today = calendar.startOfDay(for: .now)
        let next = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.map(ScoreEntry.init)
        completion(Timeline(entries: [ScoreEntry(date: .now)] + next, policy: .atEnd))
    }
}

/// 다섯 줄 위의 두 마디. 악보는 어느 언어에서나 왼쪽에서 오른쪽으로 읽는다.
struct BarsView: View {
    let bars: DailyBars

    var body: some View {
        Canvas { context, size in
            let gap = min(size.height / 9, size.width / 22)          // 줄 사이
            let bottom = size.height / 2 + gap * 2                   // 맨 아랫줄 (미)
            let ink = GraphicsContext.Shading.style(.primary)
            func line(_ from: CGPoint, _ to: CGPoint, _ width: CGFloat) {
                context.stroke(Path { $0.move(to: from); $0.addLine(to: to) }, with: ink, lineWidth: width)
            }
            for i in 0..<5 {
                let y = bottom - CGFloat(i) * gap
                line(CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y), 0.7)
            }
            context.draw(Text(verbatim: "\u{1D11E}").font(.system(size: gap * 6.6)),
                         at: CGPoint(x: gap * 1.7, y: bottom - gap * 1.75))

            let start = gap * 4, beat = (size.width - start - gap * 0.6) / 8.4
            func x(_ b: Int) -> CGFloat { start + beat * (CGFloat(b) + 0.4 + (b >= 4 ? 0.4 : 0)) }
            for at in [start + beat * 4.2, size.width - 0.5] {
                line(CGPoint(x: at, y: bottom), CGPoint(x: at, y: bottom - gap * 4), 1)
            }
            for note in bars.notes {
                let c = CGPoint(x: x(note.beat), y: bottom - CGFloat(note.step - 2) * gap / 2)
                if note.step == 0 {                                   // 도는 덧줄 위
                    line(CGPoint(x: c.x - gap, y: c.y), CGPoint(x: c.x + gap, y: c.y), 0.9)
                }
                let head = Path(ellipseIn: CGRect(x: -gap * 0.62, y: -gap * 0.43, width: gap * 1.24, height: gap * 0.86))
                    .applying(CGAffineTransform(rotationAngle: -0.35).concatenating(.init(translationX: c.x, y: c.y)))
                if note.length == 1 { context.fill(head, with: ink) } else { context.stroke(head, with: ink, lineWidth: gap * 0.2) }
                let up: CGFloat = note.step < 6 ? 1 : -1              // 가운뎃줄부터는 기둥이 아래로
                line(CGPoint(x: c.x + up * gap * 0.55, y: c.y - up * gap * 0.15),
                     CGPoint(x: c.x + up * gap * 0.55, y: c.y - up * gap * 3.3), gap * 0.14)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

struct ScoreWidgetView: View {
    @Environment(\.colorScheme) private var scheme
    let bars: DailyBars

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("오늘의 두 마디").font(.subheadline.weight(.semibold))
                Spacer()
                Button(intent: PlayDailyBarsIntent(bars)) {
                    Label("재생", systemImage: "play.fill").font(.subheadline.weight(.semibold))
                }
                .tint(scheme == .dark ? Color(red: 0.506, green: 0.663, blue: 0.906) : Color(red: 0.129, green: 0.345, blue: 0.69))
            }
            BarsView(bars: bars)
        }
        .containerBackground(.background, for: .widget)
    }
}

@main
struct ScoreWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScoreWidget", provider: ScoreProvider()) { ScoreWidgetView(bars: $0.bars) }
            .configurationDisplayName("오늘의 두 마디")
            .description("머릿속으로 먼저 불러 보고, 재생해서 맞춰 보세요.")
            .supportedFamilies([.systemMedium])
    }
}
