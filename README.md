<!-- leeo-readme:v1 -->
<div align="center">

<img src="https://is1-ssl.mzstatic.com/image/thumb/Purple211/v4/42/22/ed/4222edc3-707f-16ed-8eea-ce6b5f06cf2f/AppIcon-0-0-1x_U007epad-0-1-85-220.png/512x512bb.jpg" width="120" alt="초견 아이콘">

# 초견 · StaffSinger

**오선지에 찍은 음표를 바로 들어 보기**

*Hear the notes you write*

<a href="https://apps.apple.com/kr/app/id6779262832"><img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" height="44" alt="App Store에서 받기"></a>
&nbsp;&nbsp;<a href="https://m1zz.github.io/StaffSinger/"><img src="https://img.shields.io/badge/소개_페이지-보기-1f6feb?style=for-the-badge" height="44" alt="소개 페이지"></a>

iPhone

<img src="docs/screenshots/marketing/ko/01-piano.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/02-playback.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/03-dictation.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/ipad-01-piano.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/ipad-02-playback.png" width="150" alt="스크린샷">

</div>

## 소개

처음 보는 악보, 머릿속으로만 세지 말고 소리로 들어 보세요.  
초견은 헷갈리는 두 마디를 오선지에 옮겨 적고 박자와 음높이 그대로 재생해 주는 앱입니다.

#### 오선을 탭하거나 건반으로 입력

- 오선을 길게 눌러 음높이를 고르거나, 2옥타브 피아노 건반을 눌러 음표를 넣습니다. 온음표부터 16분음표, 점음표, 셋잇단음표, 쉼표까지 고를 수 있고 방금 넣은 음표는 한 번에 지웁니다.

#### 메트로놈과 함께 재생

- 카운트인 뒤 메트로놈 클릭에 맞춰 악보를 연주하고, 지금 울리는 음표를 색으로 짚어 줍니다. 템포와 박자표는 설정에서 바꿉니다.

#### 화음과 여러 성부

- 같은 박에 음을 쌓으면 화음이 되고, 성부를 나눠 적을 수 있습니다. 조표와 높은음자리표, 가온음자리표, 낮은음자리표도 지원합니다.

#### 계이름 받아쓰기

- 메트로놈 박에 맞춰 도레미를 소리 내어 말하면 음표로 들어갑니다. 박에 맞춰 말하면 박자까지 함께 잡힙니다. 음성 인식은 기기 안에서만 처리됩니다.

#### 참고 사진

- 보고 있는 악보를 찍어 두면 화면에 함께 띄워 놓고 비교하며 옮겨 적을 수 있습니다.

합창, 성가대, 악기 레슨, 음대 입시 준비처럼 악보를 빨리 읽어야 할 때 곁에 두세요.

#### 구독 안내

- 초견 Pro 구독은 자동 갱신 구독입니다. 갱신일 24시간 전까지 해지하지 않으면 Apple 계정으로 자동 결제되며, 설정의 구독 관리에서 언제든 해지할 수 있습니다.
- 이용약관(EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
- 개인정보처리방침: https://m1zz.github.io/StaffSinger/privacy.html

## English

<details>
<summary><b>StaffSinger: Sight-Reading</b> — Hear the notes you write</summary>

Don't just count a new score in your head. Hear it.  
StaffSinger lets you copy a confusing passage onto a staff and plays it back with the exact rhythm and pitch.

#### Tap the staff or use the keys

- Press and hold the staff to choose a pitch, or tap the two-octave piano keyboard to add a note. Choose from whole notes down to sixteenths, dotted notes, triplets and rests, and remove the note you just added in one tap.

#### Play along with a metronome

- After a count-in, the score plays to the metronome click and the note that is sounding is highlighted in color. Change the tempo and time signature in Settings.

#### Chords and multiple voices

- Stack notes on the same beat to make a chord, and split the music into separate voices. Key signatures and treble, alto and bass clefs are supported.

#### Solfege dictation

- Say the note names in time with the metronome and they go onto the staff as notes. Speak on the beat and the rhythm is captured too. Say do re mi fa sol la ti in English; speech recognition runs entirely on your device.

#### Reference photo

- Take a photo of the score you are reading and keep it on screen to compare while you copy it out.

Keep it beside you for choir, church music, instrument lessons and music school entrance prep, whenever you need to read music quickly.

#### Subscriptions

- StaffSinger Pro is an auto-renewing subscription. Payment is charged to your Apple Account, and the subscription renews unless canceled at least 24 hours before the current period ends. Manage or cancel anytime in Settings.
- Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
- Privacy Policy: https://m1zz.github.io/StaffSinger/en/privacy.html

</details>

## 만든 방식

- iOS · Swift · SwiftUI
- 지원: iPhone
- 소개 페이지: https://m1zz.github.io/StaffSinger/
- App Store: https://apps.apple.com/kr/app/id6779262832

## 개발 노트

<details>
<summary>이전 README · 개발 기록</summary>

<!-- leeo-readme:old -->
# StaffSinger 🎼

오선지에 음표를 찍고, **박자와 음높이를 실제 소리로 들려주는** iOS 앱.
"Music Drawing Notation" 류의 앱을 직접 구현한 것으로, 초견(sight-reading) 시
복잡한 박자나 화음 파트를 귀로 확인하는 데 초점을 맞췄습니다.

## 페인 포인트 → 해결

| 문제 | 이 앱의 접근 |
|------|------------|
| 처음 보는 악보의 복잡한 박자가 머릿속에서 안 그려짐 | **메트로놈 클릭 + 카운트인**으로 박을 명확히 들려줌. 재생 중 현재 음표가 주황색으로 하이라이트됨 |
| 화음 파트를 음표만 보고 못 읽음 | **화음 모드(chord mode)**: 같은 박에 음을 쌓으면 동시에 울림. 편집 중에도 즉시 들림 |
| 음높이가 헷갈림 | 음표 선택 시 **C4 / 솔 / 4분음표** 처럼 음이름·계이름·음길이를 표시 |

## 핵심 사용 흐름

1. 오선을 **탭** → 탭한 위치의 음높이로 음표 추가 (추가 즉시 소리 남)
2. 하단 툴바에서 **음길이**(온음표~16분음표) 선택
3. **화음** 버튼을 켜고 음을 추가하면 선택한 음 위에 쌓임 → 화음
4. 음표 선택 후 **♯ / ♭ / ±8va**로 반음·옥타브 이동
5. 상단 **▶︎** 재생 → 메트로놈/카운트인과 함께 박자·음 확인

## 빌드

1. `StaffSinger.xcodeproj`를 Xcode 15+ 에서 열기
2. 타깃 디바이스(또는 시뮬레이터) 선택 후 ⌘R
3. 최소 배포 타깃: iOS 16.0

코드 서명은 Automatic으로 설정돼 있습니다. 실기기 설치 시
`PRODUCT_BUNDLE_IDENTIFIER`(`com.devkoan.StaffSinger`)와 팀만 본인 것으로 바꾸세요.

## 사운드 (중요)

기본 상태에서도 `AVAudioUnitSampler`의 내장 음원으로 소리가 납니다.
**더 좋은 피아노/우드블록 음색**을 원하면 General MIDI SoundFont(.sf2)를
`FluidR3.sf2` 이름으로 앱 타깃에 추가하세요. 무료 SoundFont 예:

- FluidR3_GM (널리 쓰이는 무료 GM 사운드폰트)

파일을 프로젝트에 드래그하고 "Copy items if needed" + 타깃 체크만 하면
`AudioEngine.loadSounds()`가 자동으로 로드합니다. (program 0 = Grand Piano,
program 115 = Woodblock 클릭)

## 아키텍처

```
Models/
  MusicModels.swift     Pitch · NoteDuration · ScoreNote · Score (chordGroups)
  ScoreViewModel.swift  편집 로직 (추가/이동/삭제/화음/설정)
Audio/
  AudioEngine.swift     AVAudioEngine + Sampler, 박자 정확 스케줄러, 메트로놈, 카운트인
Notation/
  StaffLayout.swift     pitch ↔ Y좌표 변환, 레저라인 (순수 geometry)
  StaffView.swift       오선/음자리표/음표 렌더 + 탭으로 음표 추가
Views/
  ContentView.swift     전체 조립
  TransportBar.swift     재생/템포/박자표/설정
  EditorToolbar.swift    음길이·화음·음이동·쉼표·삭제
```

### 설계 메모

- **화음 = 같은 `beatOffset`을 가진 여러 `ScoreNote`.** 모델을 평평하게 유지해
  편집과 스케줄링이 단순해집니다. `Score.chordGroups`가 시간순으로 묶어 줍니다.
- **스케줄러는 박(beat) 단위로 동작**하고 템포로 초를 환산합니다. 메트로놈은
  별도 Task로 동시에 돌려 긴 음/화음 중에도 박이 들립니다.
- `beats`는 4분음표 = 1.0 기준. 6/8 등은 `quarterBeatsPerMeasure`로 환산합니다.

## 지원 · 개인정보처리방침

GitHub Pages로 제공됩니다 (`docs/` 폴더):

- **지원 페이지**: https://m1zz.github.io/StaffSinger/support.html — FAQ, 문의처
- **개인정보처리방침**: https://m1zz.github.io/StaffSinger/privacy.html — 개인정보를 수집하지 않습니다. 익명 사용 통계·오류 보고만 iCloud(CloudKit)로 보냅니다

## 다음 단계 아이디어

- MusicXML / MIDI 임포트(기존 악보 불러오기) — 진짜 "초견 도우미"가 되려면 핵심
- 마디 단위 구간 반복(A–B 루프) 연습
- 음표 가로 드래그로 박 위치 이동, 빔(beam) 그룹핑
- 베이스 음자리표 / 큰 보표(grand staff)
- 카메라로 악보 스캔 → 자동 채보 (OMR)
<!-- /leeo-readme:old -->

</details>

---

<p align="center">만든 사람 <a href="https://github.com/M1zz">Leeo</a> · 다른 앱도 보러 오세요</p>
