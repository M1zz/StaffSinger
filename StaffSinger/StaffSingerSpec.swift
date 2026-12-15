//
//  StaffSingerSpec.swift
//  StaffSinger
//
//  LeeoKit이 요구하는 앱 계약 구현 (리뷰 요청·만족도·피드백 설정).
//
//  LeeoKit 3.x 부터 `legal`(법적 링크)과 `monetization`(수익모델)은 기본값이
//  없다 — 앱마다 한 번은 반드시 답하게 하려는 의도라, 여기서 명시한다.
//

import Foundation
import LeeoKit

enum StaffSingerSpec: LeeoAppSpec {
    static let appName = "StaffSinger"
    static let developerEmail = "leeo@kakao.com"
    static let feedback = LeeoFeedbackConfig(containerIdentifier: "iCloud.com.Ysoup.FeedbackHub", appIdentifier: "com.devkoan.StaffSinger")

    /// GitHub Pages(`docs/`)로 서비스하는 지원·개인정보 페이지.
    /// 계정 개념이 없는 완전 오프라인 앱이라 `createsAccounts`는 false,
    /// 계정·데이터 삭제 안내 페이지도 필요 없다.
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/StaffSinger/privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/StaffSinger/support.html")!,
        createsAccounts: false)

    /// 무료 · Pro 두 칸 (→ Pro/StaffSingerPro.swift).
    /// 음표를 찍고 듣는 것은 전부 무료, 손을 덜어 주는 두 가지만 Pro 이고 각각 세 번씩 무료로 써 본다.
    /// Pro 는 주 · 월 · 연 구독과 평생, 구독자에게만 보이는 졸업 평생가.
    ///
    /// ⚠️ 팁 상품은 여기 넣지 않는다(아래 `StaffSingerTip`). 넣으면 팁을 낸 사람이 Pro 가 된다.
    static let monetization = LeeoMonetization.freemiumSubscription(
        LeeoSubscriptionConfig(
            productIDs: ProProduct.all,
            // 자체 약관이 없으므로 애플 표준 사용권 계약(EULA)을 건다. 구독을 파는 앱의 심사 필수 항목이다.
            termsURL: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!,
            gate: LeeoGatePolicy(
                freeLimits: Dictionary(uniqueKeysWithValues: ProFeature.allCases.map { ($0.rawValue, ProFeature.freeUses) })),
            // 선물하기 — Pro 1개월 · 1년 구독 선물. 보내는 사람이 소모성 선물 상품을 사면 허브 공개 DB 의
            // 오퍼 코드 묶음에서 한 장을 App Store 사용 링크로 보낸다. 여는 것은 App Store 다(지침 3.1.1).
            // ⚠️ 선물 상품은 productIDs 에 넣지 않는다. 넣으면 선물을 산 사람이 Pro 가 된다.
            moreGifts: [
                (ProProduct.giftMonthly, ProProduct.monthly, LeeoGiftTerm.month),
                (ProProduct.giftYearly, ProProduct.yearly, .year),
            ].map { gift, grants, term in
                LeeoGiftConfig(productID: gift, grantsProductID: grants,
                               containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
                               sellsGifts: true, term: term)
            }))

    /// App Store 앱 ID — 리뷰 링크 · 친구에게 소개하기에 쓴다.
    static var appStoreID: String? { "6779262832" }

    /// 익명 사용 통계 → FeedbackHub. 없으면 bootstrap 이 스냅샷·app_open 을 건너뛴다.
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: StaffSingerSpec.self)
}

// MARK: - 팁 (개발자 응원하기)

/// 팁은 Pro 와 상관없다. 팁 엔진을 여기 하나 두고, 앱을 열 때 `startStandalone()` 을 부른다.
@MainActor
enum StaffSingerTip {
    static let tipJar = LeeoTipJar(config: LeeoTipJarConfig(productIDs: [
        "com.devkoan.StaffSinger.tip.small",
        "com.devkoan.StaffSinger.tip.medium",
        "com.devkoan.StaffSinger.tip.large",
    ]))
}

/// 팁을 부탁할 만한 순간 — 지금까지 **목소리로 받아써 악보에 넣은** 음표 수. 큰 것부터.
enum StaffSingerTipMoments {
    static let dictatedNotes = [2000, 500, 100]
    private static let key = "tip.dictatedNotes"

    /// 받아쓴 음표를 악보에 넣었을 때 센다.
    static func recordDictated(_ count: Int) {
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: key) + count, forKey: key)
    }

    static func reached(dictatedNotes n: Int) -> [LeeoTipMoment] {
        dictatedNotes.filter { n >= $0 }.map { threshold in
            LeeoTipMoment(id: "dictated.\(threshold)",
                          message: String(localized: "지금까지 목소리로 음표 \(n)개를 받아썼어요", locale: .app,
                                          comment: "Tip ask card: how many notes the person has dictated by voice so far"))
        }
    }

    static var reachedNow: [LeeoTipMoment] {
        reached(dictatedNotes: UserDefaults.standard.integer(forKey: key))
    }
}
