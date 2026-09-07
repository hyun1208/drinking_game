# Backlog — 범위 밖 아이디어

작성: 2026-09-06 15:43 KST
규칙: 안건 진행 중 발견한 범위 밖 개선은 **여기 한 줄로만** 남긴다. 바로 고치지 않는다.

형식: `- [발견일] [발견자] 내용 (근거 위치)`

---

## 다음 안건 후보 (로드맵에서 이월)

- [2026-09-06] [Claude] 익명 로그인 도입 — 배포 마찰의 근원, Chrome 강제 이동 스크립트까지 함께 제거 가능 (roadmap D2·D4)
- [2026-09-06] [Claude] go_router + `/r/:code` 딥링크 — 초대 링크·QR·재접속 복구가 전부 여기서 파생 (roadmap D1·P6)
- [2026-09-06] [Claude] 초대 QR + 공유 시트 + OG 메타태그 (roadmap D3·D5)
- [2026-09-06] [Claude] 게임 프레임워크 추출 — 게임 1개당 5파일 복붙 해체 (roadmap A1)
- [2026-09-06] [Claude] 카탈로그 단일 소스화 — `gameCatalog` / `playableGameTypeIds` / 라우터 switch 3중 관리 (roadmap A2)
- [2026-09-06] [Claude] 게임 상태 전이 트랜잭션화 + 낙관적 잠금 (roadmap A4)
- [2026-09-06] [Claude] `pruneStaleParticipants` 스케줄 함수로 이전 (roadmap A5)
- [2026-09-06] [Claude] `deleteRoom` 재귀 삭제로 교체 — 서브컬렉션 하드코딩 열거 제거 (roadmap A6)
- [2026-09-06] [Claude] Firestore TTL 정책 실제 설정 여부 확인 (roadmap A7)
- [2026-09-06] [Claude] GitHub Actions — analyze + test + Hosting preview 배포 (roadmap Q1)
- [2026-09-06] [Claude] 예외 → 사용자 문구 매핑 계층. 현재 `e.toString()` 노출 (roadmap Q3)
- [2026-09-06] [Claude] 홈 "테이블 위의 방" 전체 공개 — 모르는 사람 난입 (roadmap P1)
- [2026-09-06] [Claude] 방 인원 상한 없음 (roadmap P2)
- [2026-09-06] [Claude] 앱 내 19+ 고지 · 음주 책임 문구 부재 — 스토어 심사 리스크 (roadmap P5)
- [2026-09-06] [Claude] `README.md`가 Flutter 기본 템플릿 43바이트 그대로 (roadmap Q5)
- [2026-09-06] [Claude] `docs/completion-checklist.md` 수치 오류 — "21종 중 19종"이나 실제는 23종 중 21종 (roadmap A3)
- [2026-09-06] [Claude] 워킹트리에 `flutter_01.log` 방치 (roadmap Q7)
- [2026-09-06] [Claude] Android 릴리즈 서명이 debug 키 — Play 업로드 불가 (roadmap D6)

---

## 진행 중 발견 (여기에 추가)

- [2026-09-07] [Claude] N5 — 방 생성 후 비밀번호 변경·해제 불가 (`hasPassword`/`passwordSalt`가 room update 화이트리스트에 없음). 의도한 제약인지 확정 필요 (audit §3-N5)
- [2026-09-07] [Claude] N6 — `passwordProof`가 참가자 문서에 영구 저장되어 무효화 수단이 없음. Phase 2 Functions 전환 시 해소 (audit §3-N6)
- [2026-09-07] [Claude] N7 — `game/**`가 멤버 전원 무제한 write. 멤버에 의한 패배자·턴 조작 가능. 위협모델 T6은 비멤버만 다뤘음 (audit §3-N7)
- [2026-09-07] [Claude] N9 — `createRoom` 순차화로 원자성 상실. 중간 실패 시 아무도 입장 못 하는 고아 방 발생 가능 (audit §3-N9)
- [2026-09-07] [Claude] BUILD 문서 템플릿에 **"이 기준이 검증하지 *않는* 것"** 절을 표준으로 추가 (audit §7)
- [2026-09-07] [Cursor] N3 — 호스트 stale 시 자동 방 삭제 분기가 방장-only prune 이후 죽은 코드. TTL 콘솔 확인은 사람 작업; 스케줄 함수는 Phase 2 (audit §3-N3)
- [2026-09-07] [Cursor] R3·R4 실기기/2-클라이언트 스모크는 이 환경에서 자동화 불가 — CLOSE 전 사람이 실행 (audit §6)
- [2026-09-07] [Claude/Cursor] C-2 — `_dealCards` / `assignBatch`가 참가자·미선택 카드 21+일 때 rules get/exists 한도(20) 초과 가능. 방 인원 상한(P2)과 함께 청크 또는 상한 (audit-2 §C-2)
- [2026-09-07] [Claude/Cursor] C-3 — 청크 상수 상호 참조 주석 추가됨; 단일 소스 강제(생성기/공유 파일)는 미적용 — 회귀 시 재검토 (audit-2 §C-3)
- [2026-09-07] [Claude] B-2 — `customMissions`/`customWords`의 `is list`는 원소 타입 미검사. `room.dart`의 `.cast<String>()`이 지연 검사라 설정 화면·게임 시작 시 TypeError. `.whereType<String>().toList()`로 방어 (audit-3 §B-2)
- [2026-09-07] [Claude] B-3 — `customMissions`/`customWords` 길이 상한 없음. arrayUnion 반복으로 문서 1MB까지 증가 가능. 규칙에 `size() <= 100` 검토 (audit-3 §B-3)
- [2026-09-07] [Claude] **App Check 도입 — 최우선.** 익명 로그인 도입 후 `isSignedIn()`은 더 이상 장벽이 아니다(익명 토큰은 Firebase REST API로 발급 가능). 방 생성 스팸·코드 무작위 대입의 근본 대응 (anonymous-auth-spec §3)
- [2026-09-07] [Claude] 익명 계정 자동 정리(30일)는 Identity Platform 업그레이드 필요 — 비용·정책 판단 (anonymous-auth-spec §5-1)
- [2026-09-07] [Claude] `users/{uid}` 문서가 익명 사용자마다 누적. TTL·정리 정책 없음 (anonymous-auth-spec §7)
- [2026-09-07] [Claude] 방 생성 개수 제한 없음 — 익명 도입 시 스팸 가능 (anonymous-auth-spec §7)
- [2026-09-07] [Cursor] `firebase_auth_mocks` linkWithCredential이 anon→Google 전환 assertion 실패 — uid 보존은 실기기/R3로만 확인 (anonymous-auth-build §3)
- [2026-09-07] [Claude] A3 — `pendingNicknameProvider`가 메모리 전용. 익명 로그인 성공 후 프로필 쓰기 전 앱 종료 시 닉네임이 '익명'으로 유실 (anon-auth-audit §3-A3)
- [2026-09-07] [Claude] A4 — `LoginScreen`이 도달 불가 죽은 코드(`login_screen_test.dart`도 함께 정리). `JoinRoomScreen.initialRoomName` 삭제, `initialCode`는 딥링크에서 재사용하므로 존치 (anon-auth-audit §3-A4)
- [2026-09-07] [Claude] 프로토콜 §3-6 보강 — 「넓힌 표면」에 "이번 변경으로 의미가 달라진 기존 UI·동작"을 명시 (anon-auth-audit §5)
- [2026-09-07] [Claude] D-1 — `_handleCredentialAlreadyInUse`가 `signOut()` 후 `signInWithGoogle()`을 호출. 팝업 취소 시 익명 계정만 잃고 로그아웃 상태로 남음. **`signOut()` 한 줄 삭제로 해결** (Firebase는 익명 세션 위에서 바로 교체 로그인 가능) (anon-auth-audit-2 §D-1)
- [2026-09-07] [Cursor] deleteRoom이 `private` 컬렉션 list를 호출해 production에서 PERMISSION_DENIED — `private/auth` 경로로만 삭제하도록 수정·배포 (rules `allow read: if false`와 충돌)
