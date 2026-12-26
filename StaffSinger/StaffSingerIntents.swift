//
//  StaffSingerIntents.swift
//  StaffSinger
//
//  Siri · 단축어로 바로 시작한다.
//   - "초견으로 악보 찍어줘": 카메라를 연다(찍으면 음표로 읽는다).
//   - "초견 재생": 지금 악보를 들려준다.
//   - "초견 계이름 받아쓰기": 도레미로 말해 음표를 적는 화면을 연다.
//   - "초견으로 음 들려줘": 계이름 글("도 레 미 솔", "C4:4 E4:8")을 받아 악보에 적고 들려준다.
//     다른 앱 · 단축어가 만든 글도 그대로 받는다. 받아쓰기와 같은 Pro 체험(세 번)을 쓴다.
//
//  악보는 한 장뿐이라 앱을 열지 않고 돌려줄 기록이 없다 — 대답형 단축어는 두지 않는다.
//

import AppIntents
import Foundation

@MainActor @Observable
final class StaffSingerRouter {
    enum Request: Equatable { case scan, play, dictation, notes(String) }
    static let shared = StaffSingerRouter()
    /// 첫 화면이 받아 실행하고 비운다.
    var request: Request?
}

struct ScanScoreIntent: AppIntent {
    static let title = LocalizedStringResource("악보 찍기", comment: "Siri: open the camera to scan sheet music")
    static let description = IntentDescription(
        LocalizedStringResource("카메라로 악보를 찍어 음표로 읽습니다.", comment: "Siri: scan score description")
    )
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        StaffSingerRouter.shared.request = .scan
        return .result()
    }
}

struct PlayScoreIntent: AppIntent {
    static let title = LocalizedStringResource("악보 재생", comment: "Siri: play the current score")
    static let description = IntentDescription(
        LocalizedStringResource("지금 악보를 소리로 들려줍니다.", comment: "Siri: play score description")
    )
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        StaffSingerRouter.shared.request = .play
        return .result()
    }
}

struct SolfegeDictationIntent: AppIntent {
    static let title = LocalizedStringResource("계이름 받아쓰기", comment: "Siri: open solfège dictation")
    static let description = IntentDescription(
        LocalizedStringResource("도레미로 말하면 음표로 적습니다.", comment: "Siri: dictation description")
    )
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        StaffSingerRouter.shared.request = .dictation
        return .result()
    }
}

struct PlayNotesFromTextIntent: AppIntent {
    static let title = LocalizedStringResource("계이름 글로 들려주기", comment: "Siri: write notes from text and play them")
    static let description = IntentDescription(
        LocalizedStringResource("\"도 레 미 솔\"이나 \"C4:4 E4:8\" 같은 글을 음표로 적고 바로 들려줍니다.",
                                comment: "Siri: play notes from text description. Keep the note examples as they are")
    )
    static let openAppWhenRun = true

    @Parameter(title: LocalizedStringResource("계이름", comment: "Siri: the notes to write, as text"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어떤 음을 적을까요?", comment: "Siri: asks for the notes")))
    var notes: String

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$notes) 들려주기")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard !ScoreTextFormat.parse(notes).isEmpty else { throw NotesIntentError.unreadable }
        StaffSingerRouter.shared.request = .notes(notes)
        return .result()
    }
}

enum NotesIntentError: Error, CustomLocalizedStringResourceConvertible {
    case unreadable
    var localizedStringResource: LocalizedStringResource {
        LocalizedStringResource("음표로 읽을 수 있는 계이름이 없어요.", comment: "Siri: the text had no notes")
    }
}

struct StaffSingerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ScanScoreIntent(),
            phrases: [
                "Take a photo of my sheet music with \(.applicationName)",
                "Scan sheet music with \(.applicationName)",
                "Scan a score with \(.applicationName)"
            ],
            shortTitle: "Scan Score",
            systemImageName: "camera.viewfinder"
        )
        AppShortcut(
            intent: PlayScoreIntent(),
            phrases: [
                "Play my sheet music with \(.applicationName)",
                "Play the score in \(.applicationName)",
                "\(.applicationName) play"
            ],
            shortTitle: "Play Score",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: SolfegeDictationIntent(),
            phrases: [
                "Write down the notes I sing in \(.applicationName)",
                "Dictate notes in \(.applicationName)",
                "Sing notes into \(.applicationName)"
            ],
            shortTitle: "Note Dictation",
            systemImageName: "mic"
        )
        AppShortcut(
            intent: PlayNotesFromTextIntent(),
            phrases: [
                "Play these notes in \(.applicationName)",
                "Play notes in \(.applicationName)",
                "Write notes in \(.applicationName)"
            ],
            shortTitle: "Play Notes",
            systemImageName: "music.note.list"
        )
    }
}
