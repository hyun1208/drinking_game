# BUILD · 익명 로그인 도입

작성: 2026-09-07 14:40 KST
작성자: Cursor
단계: BUILD
선행 문서: `2026-09-07-anonymous-auth-spec.md` · `docs/ai-collab-protocol.md`

---

## 1. 한 줄 상태

규칙 `rooms` get/list 분리 + 홈 방 목록 제거 + 닉네임 익명 진입 + Google 승격(`linkWithGoogle`) + Chrome 강제 리다이렉트 제거. **rules 44/44 · flutter 330 PASS.** Firebase 콘솔 익명 제공업체 활성화·R3/R4 스모크는 사람. **deploy 안 함.**

---

## 2. 변경 파일

| 파일 | 내용 |
| --- | --- |
| `firestore.rules` | `allow get` / `allow list: if false` |
| `test_rules/rules.test.js` | anon-1…7 (+ 기존 0–35 회귀 = 기준 8) |
| `lib/src/auth/auth_repository.dart` | `signInAnonymously`, `linkWithGoogle`, credential factory |
| `lib/src/auth/auth_providers.dart` | `pendingNicknameProvider` (Notifier) |
| `lib/src/auth/nickname_entry_screen.dart` | **신규** — 닉네임 + 시작하기 + Google로 계속 |
| `lib/src/auth/login_screen.dart` | Google 전용 선택지 카피 정리 |
| `lib/src/widgets/auth_gate.dart` | 미로그인 → NicknameEntryScreen; 닉네임→프로필 |
| `lib/src/profile/profile_repository.dart` | `nickname` 필수 파라미터 |
| `lib/src/profile/user_profile.dart` | `googleDisplayName` nullable |
| `lib/src/profile/profile_screen.dart` | 익명 승격 버튼 + 안내 |
| `lib/src/home/home_screen.dart` | 「테이블 위의 방」 제거 |
| `lib/src/room/room_repository.dart` | `watchWaitingRooms` 삭제 |
| `lib/src/room/room_providers.dart` | `waitingRoomsProvider` 삭제 |
| `web/open_in_chrome.js` | 강제 intent/Chrome scheme 제거, 배너만 |
| `test/…` | auth/home/profile/room/auth_gate 갱신 |

---

## 3. 사양 이탈 / 반박

| 항목 | 내용 |
| --- | --- |
| `linkWithGoogle` uid 단위 테스트 | `firebase_auth_mocks`의 `linkWithCredential`이 anon→non-anon 전환 시 assertion 실패. **프로덕션 API는 uid 유지**(Firebase 문서). 단위는 throw 경로만 검증; **기준 11은 R3 스모크로 확인** |
| 인앱 UA 분기 | SPEC은 “판별되면 안내”. 웹에서는 익명 프로필에 **상시 짧은 안내**를 둠(UA 스니핑 패키지 미도입). R4와 함께 사람 확인 |

---

## 4. 이번 수정이 넓힌 권한/표면

- **`isSignedIn()` ≈ 누구나** — 익명 토큰 REST 발급 가능. 방 **단일 get·생성**은 서명만으로 가능 (SPEC §3).
- 완화: **`rooms` list 전면 차단** + 홈 열거 UI 제거 → 코드 전수 나열 경로 봉쇄.
- Google 로그인 없이도 방 생성·참가 가능 → **생성 스팸·users 누적** 표면 확대 (App Check backlog).
- Chrome 강제 이동 제거 → 인앱 브라우저에서 **플레이는 쉬워짐**, Google **승격**만 여전히 팝업에 의존.

---

## 5. 이 기준이 검증하지 *않는* 것

SPEC §7과 동일 + BUILD 추가:

- 방 생성 스팸 / App Check / Identity Platform 자동 정리 / users TTL
- 단일 코드 무작위 대입
- `linkWithCredential` 실기기 uid 불변 (모킹 한계 → R3)
- 카카오톡 인앱 R4 실기기
- Firebase 콘솔 익명 제공업체 활성화 여부 (`operation-not-allowed`면 사람)

---

## 6. 테스트 생략 시 변경 파일 목록

이번 라운드 **생략 없음.** rules + flutter 전부 재실행.

---

## 7. 실행 결과 원문

```text
# rules
ℹ tests 44
ℹ pass 44
ℹ fail 0
+  Script exited successfully (code 0)

# flutter test
01:32 +330: All tests passed!

# flutter analyze
45 issues found.  # all info; warning 0 error 0 (exit 1 from infos only)
```

---

## 8. 사람에게

1. **Firebase 콘솔 → Authentication → Sign-in method → Anonymous 활성화** (미활성 시 `operation-not-allowed`)
2. (선택) Identity Platform 업그레이드·익명 30일 정리 — 비용 판단
3. R3: 익명 A 방 생성, 익명 B 코드 참가
4. R4: 카카오톡 인앱에서 강제 이동 없이 진입·플레이
5. OK면 hosting + rules 배포 (`firebase deploy` — 명시적 요청 시)

---

## Claude AUDIT 경로

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-spec.md
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-build.md
C:\fluter_data\drinking_game\drinking_game\docs\handoff\backlog.md
C:\fluter_data\drinking_game\drinking_game\firestore.rules
C:\fluter_data\drinking_game\drinking_game\lib\src\auth\nickname_entry_screen.dart
C:\fluter_data\drinking_game\drinking_game\web\open_in_chrome.js
```

작성: 2026-09-07 14:40 KST

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-build.md
```
