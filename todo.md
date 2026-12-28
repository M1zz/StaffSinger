# StaffSinger TODO

## 유료 순간 고치기 (2026-12-28, 빌드 확인 전)
- [x] 계이름 받아쓰기 시트와 채보 결과 알림에 "무료 체험 N번 남음" 을 보인다 (`ProAccess.freeUsesLeft` 를 처음으로 화면에 씀)
- [x] 마지막 무료 체험이 성공한 직후(1.5초 뒤) 그 기능의 페이월을 한 번 권한다 (`ContentView.used`)
- [x] 페이월이 뜰 때 `paywallShown(reason:)`, 막힐 때 `gateBlocked(key:)` 를 남긴다. 이유: `dictation` · `transcribe` · `dictation_lastFree` · `transcribe_lastFree` · `settings`
- [ ] 채보 단추로 마지막 체험을 썼을 때는 결과 알림창이 떠 있어 제안이 서지 않는다(다음에 누를 때 막힘). 알림을 닫은 뒤로 미룰지 정할 것
- [ ] 사람이 정할 것: Pro 가 입력 지름길 둘뿐이고 하나는 "(실험)" 이다. Pro 에 더할 것이 있는지

## 아이폰 듀오 대응 (2026-10-30, 듀오 시뮬레이터 빌드 성공 · 실기기 확인 안 함)
- [x] 루트에 `.foldAware()` (LeeoKit 3.26.1 Fold) — 시트 · 알림창이 접힌 선을 비킨다
- [x] 펴면 위(가로면 오른쪽) 악보 | 아래(왼쪽) 건반 · 음표 도구. 아래 판은 건반이 기본이고, 음표 도구를 열면 그 자리를 쓴다 (`ContentView.pianoUp`)
- [x] 참고 사진도 악보와 같은 판에 뜬다. 설정 패널은 판 폭까지만(최대 360pt)
- [x] 펼친 판이 좁으면(가로로 펴면 약 460pt) 음길이 줄 · 음표 도구 줄을 옆으로 밀어 본다 (`fitsPane`). 접혀 있으면 그대로
- [x] 카메라 · 자르기 전체 화면은 `.foldConfined()`
- [x] 글자만 있던 툴바 단추에 아이콘(취소 · 악보로 변환 · 완료 · 닫기)
- [x] 계이름 받아쓰기 시트의 취소 · 악보에 넣기에도 아이콘 (2026-10-31)
- [x] 로드맵 `fold` 를 '만들고 있어요'로
- [ ] 이 앱은 가로 전용이라 펼친 화면은 늘 왼쪽 | 오른쪽이다. 실기기에서 건반 폭 · 음표 도구 줄 확인
- 확인 방법: Xcode 27.1 로 듀오 시뮬레이터에 빌드, 실행 인자 `-FoldPretend` 로 펼친 배치를 본다 (DEBUG). ⚠️ 27.0 빌드는 듀오에서 호환 틀로 뜬다


## 완료
- [x] 빌드 에러 점검 — `xcodebuild` 결과 **BUILD SUCCEEDED** (에러 없음)
- [x] iOS 시뮬레이터(iPhone 17 Pro)에 설치 및 실행 확인
- [x] 하단 툴바 음길이 버튼이 `?`(빈 박스)로 깨지던 문제 수정
  - 원인: 유니코드 Musical Symbols 블록(U+1D1xx: 𝅝 𝅗𝅥 𝅘𝅥𝅯)을 시스템 폰트가 미지원
  - 해결: `NoteDurationGlyph`(SwiftUI Canvas)로 음표를 직접 그려 폰트 의존 제거
    (`Views/EditorToolbar.swift`)
- [x] 가로모드 전용으로 변경
  - `Info.plist`: `UISupportedInterfaceOrientations`(+`~ipad`)에서 Portrait 제거,
    LandscapeLeft/Right만 남김
  - `project.pbxproj`: `INFOPLIST_KEY_UISupportedInterfaceOrientations[sdk=iphoneos*]`
    (Debug/Release)에서 Portrait 제거
  - 빌드된 앱 Info.plist에 Landscape 두 방향만 존재함을 확인
- [x] 가로모드 화면 재설계 (사용성 + 가운데 정렬 + 하단 여백)
  - `StaffView`: GeometryReader로 오선을 **세로 중앙 정렬**, 가용 높이/너비를
    꽉 채움 (기존 topLineY:70·height:320 고정 → 동적 계산). 세로 기준 고정 높이
    합산으로 상단 바·툴바 둘째 줄이 잘리던 오버플로 해결
  - `ContentView`: StaffView를 `maxHeight: .infinity`로 유연화, 선택 정보
    스트립 가운데 정렬
  - `EditorToolbar`: 2행 액션 버튼 가운데 그룹 정렬, 프로스티드 배경을
    하단 안전영역 끝까지(`ignoresSafeArea(edges: .bottom)`) 확장 + 하단 여백 정리
- [x] 음표 입력 인터랙션 개선 + 컨트롤 토글
  - 누름→드래그→**뗄 때 음표 확정** (`StaffView` DragGesture onChanged/onEnded)
  - 떼기 전 **흐릿한 고스트 음표 + 레저라인 + 음높이 배지**(예: "F6 · 파") 표시
  - 음높이 변경 시 **미리듣기 사운드 스크럽**(`AudioEngine.previewNote/endPreview`)
    + **햅틱**(`UISelectionFeedbackGenerator`), 확정 시 임팩트 햅틱
  - `ContentView` ZStack 재설계: 오선=전체화면 캔버스, **재생 버튼만 항상 우상단**,
    메트로놈·설정·제목·음표 패널은 하단 **그래버로 함께 접기/펼치기**
  - 패널 빈 공간 터치가 오선으로 통과해 음표가 추가되던 버그 → `contentShape`로 차단
- [x] 2마디 고정 + 가운데 정렬 + 음표 도구 토글
  - `StaffView`: 가로 스크롤 제거, **정확히 2마디**(시작/중간/굵은 끝 마디줄)를
    가용 폭에 맞춰 동적 beatWidth로 배치, 좌우 여백 동일하게 **가운데 정렬**.
    2마디를 벗어나는 음표는 렌더 생략
  - `ContentView`: 음표 도구 패널 **기본 숨김**(`showControls = false`),
    우상단에 **♪ 토글 버튼** 추가(열림 시 ▼). 접힘 상태 하단은 완전히 비움
    (기존 "음표 도구" 그래버 제거)
- [x] 음표 이동 / 롱프레스 삭제 / 쉼표 자동채움 / 세이프 에어리어
  - **음표 이동**: 음표별 히트 타겟에 드래그 제스처(세로=음높이, 가로=박 스냅),
    이동 중 미리듣기+햅틱. 좌표공간 `staff` 사용, `vm.moveNote`
  - **롱프레스 삭제**: 히트 타겟에 `onLongPressGesture`(0.4s) → 삭제 + 강한 햅틱
  - 안정성: `noteLayer`를 `score.notes` 플랫 순회(id 키)로 바꿔 드래그 중 재정렬 방지.
    `tapCatcher`를 노트 레이어 아래로 내려 빈 곳=추가, 노트 위=이동/삭제로 분리
  - **재생 시 쉼표 자동채움**: `vm.fillRestsForPlayback()` — 음표 사이 빈 박과
    마지막 미완성 마디(최대 2마디)를 그리디로 표준 쉼표 묶어 채움. `play()`에서 호출
  - 쉼표 글리프도 유니코드(U+1D13x) 미지원 → `drawRest`로 직접 그림(온/2분/4분/8/16분)
  - **세이프 에어리어**: 배경만 풀블리드, 오선·컨트롤은 세이프 에어리어 내부 →
    다이나믹 아일랜드/홈 인디케이터와 겹치지 않음
- [x] 클리프 왼쪽/2번째 마디 오른쪽 잘림 수정
  - 원인: ZStack 첫 자식 `Color.ignoresSafeArea()`가 ZStack을 풀스크린으로
    확장 → StaffView가 세이프 에어리어를 무시하고 가장자리까지 깔려 클리프/끝
    마디가 다이나믹 아일랜드·홈 인디케이터에 붙음
  - 해결: 배경을 ZStack 자식이 아니라 `.background(Color…ignoresSafeArea())`로
    이동 → 콘텐츠는 세이프 에어리어 존중, 배경만 풀블리드.
    landscape-left/right 양방향에서 여백 확보 확인
- [x] 첫 실행 시 오선지만 표시
  - 빈 악보일 때(첫 실행)는 상단 버튼(재생·음표도구·메트로놈·설정) 전부 숨기고
    오선지만 표시. 음표가 하나라도 생기면 버튼이 페이드인으로 나타남
  - `ContentView.controlsVisible = !score.notes.isEmpty || showControls`로 게이팅
  - 빈 오선을 탭하면 음표가 추가되므로 버튼 없이도 시작 가능
- [x] 높은음자리표 수직 가운데 정렬
  - SF 폰트의 트레블 클리프 글리프가 텍스트 박스 안에서 낮게 앉아 너무 낮게
    보이던 문제 → 클리프 y를 가운데 줄 기준 -22pt 올려 오선 수직 중앙에 맞춤
    (`clef()`의 `.position` y = midLineY - 22)
- [x] 클리프 정확히 정중앙 + 음표 위치 미리보기 가시성 개선
  - 클리프: 렌더링 픽셀 측정으로 보정 → `y = midLineY - 6`에서 클리프 시각
    중심이 가운데 줄과 정확히 일치(측정 오차 0.2pt)
  - 미리보기 손가락 가림 해결: 고스트를 손가락 아래가 아니라 **실제 놓일
    위치(landing beat)** 에 표시 + 음높이를 가로지르는 **점선 가이드라인(오선 전폭)**
    + 크고 선명한 음높이 라벨(예: "C6 · 도"). `GhostPreview` 뷰로 교체,
    미사용 `previewPoint` 제거

- [x] 앱 버전 1.0.1로 상향 (`project.pbxproj` MARKETING_VERSION ×4)
- [x] 가온음자리표(다, C clef)·낮은음자리표(바, F clef) 추가
  - `MusicModels.swift`: `Clef` enum(높은/가온/낮은) — `topLineMidi`(F5·G4·A3),
    `middleLineMidi`(B4·C4·D3, 기둥 방향 기준), `keySignatureOctaveShift`(0·−12·−24),
    한글 표시명. `Score.clef` 필드 추가(기본 높은음자리표)
  - `StaffLayout`: 클리프 보유 → `topLineMidi`가 클리프 의존. `diatonicSteps`·
    `pitch(diatonicStepsBelowTop:)`를 정적→인스턴스 메서드로 전환
  - `StaffView`: 클리프별 글리프 그리기(𝄞 U+1D11E / 𝄢 U+1D122 / 𝄡 U+1D121),
    조표 기준음을 클리프 옥타브로 이동, 기둥 방향을 `clef.middleLineMidi` 기준으로
  - `ScoreViewModel.setClef`, `SettingsSheet`에 "음자리표(Clef)" 세그먼트 피커
  - 테스트 5종 추가(클리프별 윗줄/가운데줄 음높이, 라운드트립) — 전체 30개 통과
  - 시뮬레이터에서 세 클리프 글리프 렌더링·위치 육안 확인
  - 가온/낮은음자리표 글리프가 박자표와 겹치던 문제: 클리프 거터를
    높은음 56 → 가온·낮은음 78로 넓혀(`metrics`의 `clefBase`) 박자표가 우측으로
    밀리게 함

- [x] 마지막 음표 길이가 기본값으로 유지 + 쉼표 입력
  - 마지막으로 고른 음길이·점음표를 `UserDefaults`에 저장(`ScoreViewModel`의
    `selectedDuration`/`selectedDotted` didSet + `savedDuration` 로드) → 앱을
    다시 열어도 4분음표로 초기화되지 않고 마지막 설정 유지
  - 쉼표 모드 추가: 음길이 줄에 쉼표 토글 버튼(`RestGlyph`), 켜면 오선을 누를 때
    현재 길이의 쉼표가 들어감(`ScoreViewModel.restMode`, `StaffView` 탭 분기).
    하단 안내 스트립에 "쉼표 모드" 표시
  - 테스트 2종 추가(길이 유지·쉼표 추가) — 전체 37개 통과
- [x] 설정 화면 잘림·쉼표 UX 개선
  - 설정 화면이 가로모드에서 상단이 잘리던 문제: `.sheet`→`.fullScreenCover`로
    바꾸고 `navigationBarTitleDisplayMode(.inline)` 적용 → 제목·완료·전 섹션 표시
  - 쉼표를 한 번 넣으면 자동으로 음표 모드 복귀(one-shot): 쉼표 모드에서 길이
    버튼을 누르면 그 길이의 쉼표가 들어가고 `restMode` 해제
  - 쉼표 박자 선택: 쉼표 모드일 때 음길이 줄이 5종 쉼표 버튼(온/2·4·8·16분)으로
    바뀌어 원하는 길이를 한 번에 입력(기존엔 4분쉼표만 쉽게 됨).
    `addRest(duration:)`로 길이 지정, 오선 탭 쉼표 분기는 제거

- [x] 설정을 전체화면 대신 사이드 팔레트로
  - 설정이 악보를 다 가려 답답하던 문제: `fullScreenCover`→ 우측에서 슬라이드되는
    360pt 팔레트(`SettingsSidePanel`)로 변경, 악보가 옆에 계속 보임
  - 왼손잡이용 좌/우 전환: 팔레트 헤더의 토글 버튼 + `@AppStorage`로 위치 저장
  - 폼을 `SettingsForm`으로 분리해 시트(`SettingsSheet`)와 팔레트가 공유,
    얕은 스크림 탭 또는 X 버튼으로 닫기

- [x] 메트로놈 비활성 아이콘 정리(배경 녹아웃 사선)
- [x] 셋잇단음표(triplet) + 가상 피아노 건반
  - `ScoreNote.triplet`: 길이를 ×2/3로 스케일(셋잇단 8분 = 1/3박). `durationLabel`에
    "셋잇단" 접두
  - `ScoreViewModel.tripletMode` + 음표 줄에 '3' 토글. 켜고 음을 넣으면 셋잇단 길이로
    들어가고, 한 박에 3개가 빔으로 묶이며 위에 '3' 표시(빔 그룹) / 대괄호+'3'(비빔 그룹)
  - `StaffView`: `tripletGroups`/`tripletLayer`로 '3'·대괄호 렌더
  - `PianoKeyboard.swift`(신규): 2옥타브 흰/검은 건반 + 옥타브 이동(◀▶), 흰 건반에
    계이름 표시. 누르면 현재 음길이로 추가(흰 건반은 조표 반영). 상단 '건반' 토글로 표시
  - 테스트 3종 추가(셋잇단 박/라벨). 길이·점 영속화로 인한 테스트 오염은 setUp에서
    키 초기화로 격리 — 전체 39개 통과

- [x] 앱 버전 1.0.2로 상향 (`project.pbxproj` MARKETING_VERSION ×4)
- [x] 텍스트로 악보 붙여넣기 (AI가 규칙대로 적어 준 악보를 오선지로)
  - `Notation/ScoreTextFormat.swift`(신규): 텍스트↔악보 변환. 토큰 한 개 = 음표
    하나(`[점][셋잇단][N옥][계이름][#/b][길이]음/쉼`). 옥타브·길이 생략 시 직전 값
    유지, 한글 계이름·영문 CDEFG 모두 인식, 잘못된 토큰은 건너뜀(전체 실패 방지).
    `ruleText`(AI에게 줄 규칙 전문) + `parse`/`serialize` 제공
  - `ScoreViewModel.importFromText`(악보 교체)·`exportToText` 추가
  - `ContentView`: 상단에 📋(`doc.on.clipboard`) 버튼 + `PasteScoreSheet`
    (규칙 복사·클립보드 붙여넣기·악보로 변환·현재 악보 복사). 2마디 초과 시 안내
  - 테스트 10종 추가(파싱·임시표·캐리오버·점/셋잇단·쉼표·영문·라운드트립) — 전체 49개 통과
  - `project.pbxproj`에 신규 파일 2개 수동 등록(앱·테스트 타깃), 빌드/테스트 성공

## 다음 단계 아이디어 (README 참고)
- [ ] MusicXML / MIDI 임포트
- [ ] 마디 단위 A–B 루프 연습
- [ ] 음표 가로 드래그로 박 위치 이동, 빔 그룹핑
- [ ] 큰 보표(treble + bass grand staff)
