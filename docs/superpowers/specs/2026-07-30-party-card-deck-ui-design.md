# 파티 카드 덱 UI 통일 설계

- 날짜: 2026-07-30
- 상태: 승인·범위 확장 반영 (셸 + 전 게임)
- 브랜치: `cursor/party-card-deck-shell-ui`

## 1. 개요

앱 전체를 **파티 카드 덱** 톤으로 통일한다. 종이 배경, 인쇄 잉크, 카드 테두리, 스탬프형 CTA를 시그니처로 쓰고, 플레이 중에는 게임 요약 설명을 항상 보이게 한다.

## 2. 시각 토큰

| 이름 | Hex | 용도 |
| :--- | :--- | :--- |
| Paper | `#FFF7E8` | 기본 배경 |
| Ink | `#262016` | 본문 |
| Stamp Red | `#D9573F` | 주 CTA / 강조 |
| Rule Teal | `#1F6075` | 보조 CTA / 라벨 |
| Felt | `#EDE0C2` | 칩·보조 면 |
| Suite Navy | `#2E3192` | 다크 악센트 |

- 제목/버튼: Gaegu
- 본문: Noto Sans KR
- 시그니처: 카드 테두리 + 스탬프 CTA 그림자

기존 `AppThemeId.neonParty` / `minimalClean` 값은 유지하고 색만 리맵한다 (프로필 저장 호환).

- `neonParty` → 어두운 카드 테이블 변형 (Ink 배경, Stamp/Teal 악센트)
- `minimalClean` → Paper 카드 덱 (기본)

## 3. 공통 컴포넌트

### 셸 (`lib/src/widgets/`)

- `AppPage` — maxWidth 480, 중앙 정렬, 선택적 카드 프레임
- `StampButton` / `InkOutlinedButton`
- `RoomListTile`, `SectionLabel`

### 플레이 (`lib/src/game/ui/` — 기존 확장)

- `GamePlayScaffold` — AppBar(설명서 아이콘 + 호스트 종료) + **상단 게임 요약 띠** + body
- `GameDescriptionBar` — `gameManualFor(id).summary` (+ 필요 시 penalty 한 줄)
- `TurnStatusBanner`, `GameResultPanel`, `NicknameLookup` (기존 유지)

플레이 화면은 진행 중에도 요약이 보이며, 책 아이콘으로 전체 설명서를 연다.

## 4. 적용 범위

### 셸

로그인, 홈, 방 만들기/참가, 로비, 카테고리/종류, 프로필, 설명서(여백·타이포), 설정 화면 공통 톤.

### 플레이 (전 19종)

이미 셸 적용: 눈치, 바니, 데스, 출석부, 홍삼, 쥐를 잡자  
이번 이관: cardDraw, roulette, choseong, baskin31, upDown, subway, sonByeongHo, kingsCup, djChain, cardUpDown, fruitChain, yiSunShin, apartment, mandu, strawberry (+ 위 6종에 설명 띠 추가)

가이드만: bottleCap, cleopatra — 설명서 화면 톤만.

## 5. 비범위

- Firestore 스키마·게임 규칙 변경
- 커스텀 앱 아이콘 자산
- 실기기 QA

## 6. 테스트

- 공통 위젯 테스트 (설명 띠, 스탬프 버튼)
- 기존 화면 테스트 문구 수정
- `flutter test` 전체 통과
