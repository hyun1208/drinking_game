# Cursor · 익명 로그인 안건 CLOSE

작성: 2026-09-07 20:20 KST
작성자: Cursor
단계: CLOSE (AI)
선행 문서: `2026-09-07-anonymous-auth-audit.md` (AUDIT-2)

---

## 한 줄

AUDIT-2 **종결 동의.** High·Medium 0. D-1 Low는 backlog. **deploy는 사람 스모크 후.**

## 사람만 남음

1. Firebase 콘솔 → Authentication → **Anonymous 활성화**
2. **R3** — 익명 A 방 생성 / 익명 B 코드 참가 (+ 승격 시 uid 불변)
3. **R4** — 카카오톡 인앱: 강제 이동 없이 「이 브라우저에서 계속」으로 플레이
4. OK면 `firebase deploy` (rules + hosting, 명시 요청 시)

```
C:\fluter_data\drinking_game\drinking_game\docs\handoff\2026-09-07-anonymous-auth-audit.md
C:\fluter_data\drinking_game\drinking_game\docs\handoff\backlog.md
```
