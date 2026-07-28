# 훈민정음(초성 게임) 구현 계획 (Plan 12)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** "말하기·맞추기" 카테고리에 새 게임 "훈민정음"(초성 게임)을 추가한다. 매 라운드마다 방 전체가 공유하는 초성 문제 하나가 주어지고, 모든 참가자가 동시에 정답을 맞히려 경쟁한다. 제한시간이 끝나면 정답을 못 맞힌 참가자 전원이 마신다.

**Architecture:** 카드뽑기/룰렛과 동일한 자리(`rooms/{code}/game/current`)를 `gameType: 'choseong'`으로 공유하며, 카드뽑기의 read-then-write(트랜잭션 없음) 저장소 패턴과 화면 구조(진행 중 뷰 / 결과 공개 뷰, 호스트 우선 자동 해소 타이머)를 그대로 재사용한다. 카드뽑기와 다른 점은 "참가자별 카드"가 아니라 "방 전체가 공유하는 단어 하나"라는 점 — 이 차이는 `guesses` 서브컬렉션(참가자별 정답 여부만 기록)으로 반영한다. 초성은 단어에서 매번 프로그램적으로 계산하며 별도 저장하지 않는다.

**Tech Stack:** Flutter + Riverpod + Cloud Firestore (기존과 동일, 신규 패키지 없음).

## Global Constraints

- 새 게임의 Firestore `gameType` 값은 `'choseong'`, 카탈로그 `id`는 `'choseong'`, 표시 라벨은 `'훈민정음'`이다.
- 정답 판정: 입력값의 앞뒤 공백만 trim하고 정답 단어와 정확히 일치해야 한다(오타 허용 없음).
- 오답을 내도 페널티 없이 라운드가 끝날 때까지 계속 재시도할 수 있다 — 오답 시도 자체는 Firestore에 기록하지 않는다.
- 라운드 진행 중, 참가자 목록에서 "누가 정답을 맞혔는지"는 실시간으로 보이지만 정답 내용/누가 무엇을 입력했는지는 결과 공개 전까지 노출하지 않는다.
- 결과 공개 시, 정답을 맞히지 못한 참가자 전원에게 고정 벌칙 문구를 부여한다. 정답을 맞힌 참가자는 결과 목록에 포함하지 않는다.
- 설정 화면에서 시작 버튼을 누른 뒤에는 `Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName))`으로 대기실까지 돌아간다(단일 `pop()` 금지 — 게임 선택자가 화면을 보지 못하게 되는 기존 버그의 재발 방지, `lib/src/room/room_lobby_screen.dart`에 정의된 `roomLobbyRouteName` 재사용).
- 카드뽑기/룰렛과 동일하게 이 기능 전체에 Cloud Functions나 트랜잭션(`runTransaction`)을 사용하지 않는다 — 클라이언트가 Firestore를 직접 read-then-write한다.
- 애니메이션, 반응형 웹 레이아웃, 가독성 전면 개선은 이번 범위 밖이다(각각 별도 계획에서 다룬다).

## File Structure

**Create:**
- `lib/src/game/choseong_word.dart` — 한글 단어에서 초성을 계산하는 순수 함수
- `lib/src/game/default_choseong_words.dart` — 기본 단어 목록
- `lib/src/game/choseong_round.dart` — `ChoseongPhase` enum + `ChoseongRound` 모델
- `lib/src/game/choseong_repository.dart` — Firestore 게임 로직
- `lib/src/game/choseong_providers.dart` — Riverpod 프로바이더
- `lib/src/game/choseong_settings_screen.dart` — 설정 화면
- `lib/src/game/choseong_screen.dart` — 플레이 화면(진행 중 / 결과 공개)

**Modify:**
- `lib/src/room/room.dart` — `customWords` 필드 추가
- `lib/src/room/room_repository.dart` — `customWords` 초기화, `addCustomWord`/`removeCustomWord`
- `lib/src/game/mission_checklist.dart` — `title`/`hintText` 파라미터 일반화(기본값은 기존 문구 그대로)
- `lib/src/game/game_catalog.dart` — `talkGuess` 카테고리에 `choseong` 등록
- `lib/src/game/game_type_screen.dart` — `choseong` 선택 시 `ChoseongSettingsScreen`으로 라우팅
- `lib/src/room/room_lobby_screen.dart` — `selectedGameType == 'choseong'`일 때 `ChoseongScreen`으로 라우팅
- `test/src/room/room_test.dart`, `test/src/room/room_repository_test.dart`, `test/src/game/game_catalog_test.dart`, `test/src/game/game_type_screen_test.dart`, `test/src/room/room_lobby_screen_test.dart`

---

### Task 1: 초성 계산 유틸 + 기본 단어 목록

**Files:**
- Create: `lib/src/game/choseong_word.dart`
- Create: `lib/src/game/default_choseong_words.dart`
- Test: `test/src/game/choseong_word_test.dart`

**Interfaces:**
- Consumes: 없음
- Produces: `String choseongOf(String word)`, `const defaultChoseongWords`

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/choseong_word_test.dart` 생성:

```dart
import 'package:drinking_game/src/game/choseong_word.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('choseongOf extracts the initial consonant of each syllable', () {
    expect(choseongOf('사과'), 'ㅅㄱ');
  });

  test('choseongOf handles a single syllable', () {
    expect(choseongOf('꿈'), 'ㄲ');
  });

  test('choseongOf handles a longer word', () {
    expect(choseongOf('노래방'), 'ㄴㄹㅂ');
  });

  test('choseongOf passes non-Hangul characters through unchanged', () {
    expect(choseongOf('K팝'), 'Kㅍ');
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/choseong_word_test.dart
```

Expected: FAIL (`choseong_word.dart`가 아직 없어 컴파일 에러)

- [ ] **Step 3: `choseong_word.dart` 구현**

`lib/src/game/choseong_word.dart` 생성:

```dart
const _choseongJamo = [
  'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ',
  'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];

const _hangulSyllableStart = 0xAC00;
const _hangulSyllableEnd = 0xD7A3;
const _jamosPerInitial = 21 * 28;

/// 완성형 한글 음절(U+AC00~U+D7A3)마다 초성 자음을 계산해 이어 붙인다.
/// 이 범위를 벗어난 문자(영문, 숫자, 공백 등)는 그대로 통과시킨다.
String choseongOf(String word) {
  final buffer = StringBuffer();
  for (final rune in word.runes) {
    if (rune >= _hangulSyllableStart && rune <= _hangulSyllableEnd) {
      final initialIndex = (rune - _hangulSyllableStart) ~/ _jamosPerInitial;
      buffer.write(_choseongJamo[initialIndex]);
    } else {
      buffer.write(String.fromCharCode(rune));
    }
  }
  return buffer.toString();
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/choseong_word_test.dart
```

Expected: PASS

- [ ] **Step 5: 기본 단어 목록 작성**

`lib/src/game/default_choseong_words.dart` 생성:

```dart
const defaultChoseongWords = <String>[
  '소주',
  '맥주',
  '치킨',
  '피자',
  '커피',
  '노래방',
  '고양이',
  '강아지',
  '여행',
  '축구',
  '영화',
  '사랑',
  '친구',
  '생일',
  '휴대폰',
];
```

이 파일은 순수 상수 목록이라 별도 테스트는 만들지 않는다(다른 태스크의 테스트에서 간접적으로 검증된다).

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/choseong_word.dart lib/src/game/default_choseong_words.dart test/src/game/choseong_word_test.dart
git commit -m "feat: add choseong calculation utility and default word list"
```

---

### Task 2: `ChoseongRound` 모델

**Files:**
- Create: `lib/src/game/choseong_round.dart`
- Test: `test/src/game/choseong_round_test.dart`

**Interfaces:**
- Consumes: `defaultChoseongWords` (Task 1, `lib/src/game/default_choseong_words.dart`)
- Produces: `enum ChoseongPhase { guessing, revealed }`, `class ChoseongRound`(필드: `roundIndex`, `totalRounds`, `guessTimeLimitSec`, `phase`, `word`, `roundEndsAt`, `wordPool`) + `ChoseongRound.fromMap(Map<String, dynamic>)`

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/choseong_round_test.dart` 생성:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/choseong_round.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a ChoseongRound', () {
    final roundEndsAt = DateTime(2026, 1, 1, 12, 0, 20);
    final round = ChoseongRound.fromMap({
      'roundIndex': 2,
      'totalRounds': 3,
      'guessTimeLimitSec': 20,
      'phase': 'guessing',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(roundEndsAt),
      'wordPool': ['사과'],
    });

    expect(round.roundIndex, 2);
    expect(round.totalRounds, 3);
    expect(round.guessTimeLimitSec, 20);
    expect(round.phase, ChoseongPhase.guessing);
    expect(round.word, '사과');
    expect(round.roundEndsAt, roundEndsAt);
    expect(round.wordPool, ['사과']);
  });

  test('fromMap parses the revealed phase', () {
    final round = ChoseongRound.fromMap({
      'roundIndex': 1,
      'totalRounds': 1,
      'guessTimeLimitSec': 20,
      'phase': 'revealed',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      'wordPool': ['사과'],
    });

    expect(round.phase, ChoseongPhase.revealed);
  });

  test('fromMap defaults wordPool to defaultChoseongWords when absent (legacy documents)', () {
    final round = ChoseongRound.fromMap({
      'roundIndex': 1,
      'totalRounds': 1,
      'guessTimeLimitSec': 20,
      'phase': 'guessing',
      'word': '사과',
      'roundEndsAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    });

    expect(round.wordPool, defaultChoseongWords);
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/choseong_round_test.dart
```

Expected: FAIL (`choseong_round.dart`가 아직 없어 컴파일 에러)

- [ ] **Step 3: `choseong_round.dart` 구현**

`lib/src/game/choseong_round.dart` 생성:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'default_choseong_words.dart';

enum ChoseongPhase { guessing, revealed }

class ChoseongRound {
  const ChoseongRound({
    required this.roundIndex,
    required this.totalRounds,
    required this.guessTimeLimitSec,
    required this.phase,
    required this.word,
    required this.roundEndsAt,
    required this.wordPool,
  });

  final int roundIndex;
  final int totalRounds;
  final int guessTimeLimitSec;
  final ChoseongPhase phase;
  final String word;
  final DateTime roundEndsAt;
  final List<String> wordPool;

  factory ChoseongRound.fromMap(Map<String, dynamic> map) {
    return ChoseongRound(
      roundIndex: map['roundIndex'] as int,
      totalRounds: map['totalRounds'] as int,
      guessTimeLimitSec: map['guessTimeLimitSec'] as int,
      phase: ChoseongPhase.values.byName(map['phase'] as String),
      word: map['word'] as String,
      roundEndsAt: (map['roundEndsAt'] as Timestamp).toDate(),
      wordPool: (map['wordPool'] as List<dynamic>?)?.cast<String>() ?? defaultChoseongWords,
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/choseong_round_test.dart
```

Expected: PASS

- [ ] **Step 5: 커밋**

```bash
git add lib/src/game/choseong_round.dart test/src/game/choseong_round_test.dart
git commit -m "feat: add ChoseongRound model"
```

---

### Task 3: Room 커스텀 단어 지원

**Files:**
- Modify: `lib/src/room/room.dart`
- Modify: `lib/src/room/room_repository.dart`
- Modify: `test/src/room/room_test.dart`
- Modify: `test/src/room/room_repository_test.dart`

**Interfaces:**
- Consumes: 없음
- Produces: `Room.customWords` 필드, `RoomRepository.addCustomWord({code, word})`, `RoomRepository.removeCustomWord({code, word})`

- [ ] **Step 1: 실패하는 테스트 추가**

`test/src/room/room_test.dart`의 마지막 `}`(파일 끝, `main()`을 닫는 `}`) 바로 앞에 새 그룹 추가:

```dart

  group('Room.customWords', () {
    test('fromMap parses customWords when present', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
        'customWords': ['삼겹살'],
      });

      expect(room.customWords, ['삼겹살']);
    });

    test('fromMap defaults customWords to an empty list when absent', () {
      final room = Room.fromMap('123456', {
        'hostUid': 'uid-host',
        'code': '123456',
        'roomName': '금요일 파티',
        'status': 'waiting',
        'selectedGameType': 'cardDraw',
        'gameSelectorUid': 'uid-host',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'lastActivityAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'expiresAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
        'password': null,
      });

      expect(room.customWords, isEmpty);
    });
  });
}
```

이 블록은 파일 마지막 `}`까지 포함한다 — 기존 마지막 `}`를 이 블록으로 교체하는 것이다.

`test/src/room/room_repository_test.dart`의 다음 코드를:

```dart
  group('RoomRepository custom missions', () {
    test('addCustomMission adds a mission and removeCustomMission removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomMission(code: code, missionText: '깜짝 미션');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

      await repository.removeCustomMission(code: code, missionText: '깜짝 미션');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), isEmpty);
    });
  });
```

다음으로 교체:

```dart
  group('RoomRepository custom missions', () {
    test('addCustomMission adds a mission and removeCustomMission removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomMission(code: code, missionText: '깜짝 미션');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), ['깜짝 미션']);

      await repository.removeCustomMission(code: code, missionText: '깜짝 미션');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customMissions'), isEmpty);
    });
  });

  group('RoomRepository custom words', () {
    test('addCustomWord adds a word and removeCustomWord removes it', () async {
      final firestore = FakeFirebaseFirestore();
      final repository = RoomRepository(firestore: firestore);
      final code = await repository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );

      await repository.addCustomWord(code: code, word: '삼겹살');

      var roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customWords'), ['삼겹살']);

      await repository.removeCustomWord(code: code, word: '삼겹살');

      roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('customWords'), isEmpty);
    });
  });
```

또한 `test/src/room/room_repository_test.dart`의 `createRoom` 테스트에서 다음 줄을:

```dart
      expect(roomSnapshot.get('customMissions'), <String>[]);
```

다음으로 교체:

```dart
      expect(roomSnapshot.get('customMissions'), <String>[]);
      expect(roomSnapshot.get('customWords'), <String>[]);
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/room/room_test.dart test/src/room/room_repository_test.dart
```

Expected: FAIL (`customWords` 필드/메서드가 아직 없음)

- [ ] **Step 3: `room.dart`에 `customWords` 필드 추가**

`lib/src/room/room.dart`에서 다음 코드를:

```dart
class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.roomName,
    required this.status,
    required this.selectedGameType,
    required this.gameSelectorUid,
    required this.createdAt,
    required this.lastActivityAt,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.hasPassword,
    required this.customMissions,
  });

  final String code;
  final String hostUid;
  final String roomName;
  final RoomStatus status;
  final String selectedGameType;
  final String gameSelectorUid;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool hasPassword;
  final List<String> customMissions;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final password = map['password'] as String?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      lastActivityAt: (map['lastActivityAt'] as Timestamp).toDate(),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: password != null && password.isNotEmpty,
      customMissions: (map['customMissions'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}
```

다음으로 교체:

```dart
class Room {
  const Room({
    required this.code,
    required this.hostUid,
    required this.roomName,
    required this.status,
    required this.selectedGameType,
    required this.gameSelectorUid,
    required this.createdAt,
    required this.lastActivityAt,
    required this.totalRounds,
    required this.pickTimeLimitSec,
    required this.hasPassword,
    required this.customMissions,
    required this.customWords,
  });

  final String code;
  final String hostUid;
  final String roomName;
  final RoomStatus status;
  final String selectedGameType;
  final String gameSelectorUid;
  final DateTime createdAt;
  final DateTime lastActivityAt;
  final int totalRounds;
  final int pickTimeLimitSec;
  final bool hasPassword;
  final List<String> customMissions;
  final List<String> customWords;

  bool isHost(String uid) => hostUid == uid;

  factory Room.fromMap(String code, Map<String, dynamic> map) {
    final roundSettings = map['roundSettings'] as Map<String, dynamic>;
    final password = map['password'] as String?;
    return Room(
      code: code,
      hostUid: map['hostUid'] as String,
      roomName: map['roomName'] as String,
      status: RoomStatus.values.byName(map['status'] as String),
      selectedGameType: map['selectedGameType'] as String,
      gameSelectorUid: map['gameSelectorUid'] as String,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      lastActivityAt: (map['lastActivityAt'] as Timestamp).toDate(),
      totalRounds: roundSettings['totalRounds'] as int,
      pickTimeLimitSec: roundSettings['pickTimeLimitSec'] as int,
      hasPassword: password != null && password.isNotEmpty,
      customMissions: (map['customMissions'] as List<dynamic>?)?.cast<String>() ?? [],
      customWords: (map['customWords'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}
```

- [ ] **Step 4: `room_repository.dart`에 `customWords` 초기화 + add/remove 메서드 추가**

`lib/src/room/room_repository.dart`에서 다음 코드를:

```dart
      'password': password,
      'customMissions': <String>[],
    });
```

다음으로 교체:

```dart
      'password': password,
      'customMissions': <String>[],
      'customWords': <String>[],
    });
```

그리고 다음 코드를:

```dart
  Future<void> addCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayUnion([missionText]),
    });
  }
```

다음으로 교체:

```dart
  Future<void> addCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayUnion([missionText]),
    });
  }

  Future<void> addCustomWord({required String code, required String word}) async {
    await _rooms.doc(code).update({
      'customWords': FieldValue.arrayUnion([word]),
    });
  }
```

그리고 다음 코드를:

```dart
  Future<void> removeCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayRemove([missionText]),
    });
  }
}
```

다음으로 교체:

```dart
  Future<void> removeCustomMission({required String code, required String missionText}) async {
    await _rooms.doc(code).update({
      'customMissions': FieldValue.arrayRemove([missionText]),
    });
  }

  Future<void> removeCustomWord({required String code, required String word}) async {
    await _rooms.doc(code).update({
      'customWords': FieldValue.arrayRemove([word]),
    });
  }
}
```

- [ ] **Step 5: 테스트 통과 확인**

```bash
flutter test test/src/room/room_test.dart test/src/room/room_repository_test.dart
```

Expected: PASS

- [ ] **Step 6: 전체 테스트 스위트 실행**

```bash
flutter test
```

Expected: 모든 테스트 PASS (`Room`을 직접 생성하는 다른 코드가 없으므로 `customWords` 필드 추가로 인한 다른 컴파일 에러는 없어야 한다)

- [ ] **Step 7: 커밋**

```bash
git add lib/src/room/room.dart lib/src/room/room_repository.dart test/src/room/room_test.dart test/src/room/room_repository_test.dart
git commit -m "feat: add room-level custom word list for the choseong game"
```

---

### Task 4: `ChoseongRepository` + Riverpod 프로바이더

**Files:**
- Create: `lib/src/game/choseong_repository.dart`
- Create: `lib/src/game/choseong_providers.dart`
- Test: `test/src/game/choseong_repository_test.dart`

**Interfaces:**
- Consumes: `ChoseongRound`/`ChoseongPhase`(Task 2), `defaultChoseongWords`(Task 1), `RoundResult`/`MissionEntry`(기존, `lib/src/game/round_result.dart`), `firestoreProvider`(기존, `lib/src/profile/profile_providers.dart`)
- Produces: `class ChoseongRepository`(`startGame`, `submitGuess`, `resolveRound`, `startNextRound`, `watchChoseongRound`, `watchSolvedUids`, `watchHistory`), `const choseongPenaltyText`, `choseongRepositoryProvider`, `choseongRoundProvider`, `choseongSolvedUidsProvider`, `choseongHistoryProvider`

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/choseong_repository_test.dart` 생성:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_round.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChoseongRepository startGame', () {
    test('creates a game/current document and sets the room to playing', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(code: code, totalRounds: 3, guessTimeLimitSec: 15);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('gameType'), 'choseong');
      expect(gameSnapshot.get('roundIndex'), 1);
      expect(gameSnapshot.get('totalRounds'), 3);
      expect(gameSnapshot.get('guessTimeLimitSec'), 15);
      expect(gameSnapshot.get('phase'), 'guessing');
      expect(defaultChoseongWords, contains(gameSnapshot.get('word')));

      final roomSnapshot = await firestore.collection('rooms').doc(code).get();
      expect(roomSnapshot.get('status'), 'playing');
      expect(roomSnapshot.get('selectedGameType'), 'choseong');
    });

    test('uses the given wordPool instead of the default list', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['커스텀단어'],
      );

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('word'), '커스텀단어');
      expect(gameSnapshot.get('wordPool'), ['커스텀단어']);
    });

    test('clears previous history and guesses when starting a new game', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final gameRef =
          firestore.collection('rooms').doc(code).collection('game').doc('current');
      await gameRef.collection('history').doc('1').set({
        'roundIndex': 1,
        'results': [],
        'completedAt': FieldValue.serverTimestamp(),
      });
      await gameRef.collection('guesses').doc('uid-host').set({'solved': true});
      final repository = ChoseongRepository(firestore: firestore);

      await repository.startGame(code: code, totalRounds: 1, guessTimeLimitSec: 20);

      final historySnapshot = await gameRef.collection('history').get();
      expect(historySnapshot.docs, isEmpty);
      final guessesSnapshot = await gameRef.collection('guesses').get();
      expect(guessesSnapshot.docs, isEmpty);
    });
  });

  group('ChoseongRepository submitGuess', () {
    test('records a correct guess and returns true', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '사과',
      );

      expect(isCorrect, isTrue);
      final guessSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .doc('uid-host')
          .get();
      expect(guessSnapshot.get('solved'), isTrue);
    });

    test('trims whitespace before comparing', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '  사과  ',
      );

      expect(isCorrect, isTrue);
    });

    test('does not record a wrong guess and returns false', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );

      final isCorrect = await repository.submitGuess(
        code: code,
        uid: 'uid-host',
        guessText: '바나나',
      );

      expect(isCorrect, isFalse);
      final guessSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .doc('uid-host')
          .get();
      expect(guessSnapshot.exists, isFalse);
    });
  });

  group('ChoseongRepository resolveRound', () {
    test('records a mission entry only for participants who did not solve it, and reveals',
        () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      await roomRepository.joinRoom(code: code, uid: 'uid-guest', nickname: '참가자');
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');

      await repository.resolveRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('phase'), 'revealed');

      final historySnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('history')
          .doc('1')
          .get();
      expect(historySnapshot.exists, isTrue);
      final results = historySnapshot.get('results') as List<dynamic>;
      expect(results, hasLength(1));
      expect(results.first['uid'], 'uid-guest');
      expect(results.first['nickname'], '참가자');
      expect(results.first['missionText'], choseongPenaltyText);
    });
  });

  group('ChoseongRepository startNextRound and watch streams', () {
    test('startNextRound picks a fresh word, advances roundIndex, and clears guesses',
        () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');
      await repository.resolveRound(code);

      await repository.startNextRound(code);

      final gameSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .get();
      expect(gameSnapshot.get('roundIndex'), 2);
      expect(gameSnapshot.get('phase'), 'guessing');
      expect(gameSnapshot.get('word'), '사과');

      final guessesSnapshot = await firestore
          .collection('rooms')
          .doc(code)
          .collection('game')
          .doc('current')
          .collection('guesses')
          .get();
      expect(guessesSnapshot.docs, isEmpty);
    });

    test('watchChoseongRound emits the current round', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(code: code, totalRounds: 1, guessTimeLimitSec: 20);

      final round = await repository.watchChoseongRound(code).first;

      expect(round?.roundIndex, 1);
      expect(round?.phase, ChoseongPhase.guessing);
    });

    test('watchSolvedUids emits the set of uids who have solved the round', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 1,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.submitGuess(code: code, uid: 'uid-host', guessText: '사과');

      final solvedUids = await repository.watchSolvedUids(code).first;

      expect(solvedUids, {'uid-host'});
    });

    test('watchHistory emits round results ordered by roundIndex', () async {
      final firestore = FakeFirebaseFirestore();
      final roomRepository = RoomRepository(firestore: firestore);
      final code = await roomRepository.createRoom(
        hostUid: 'uid-host',
        hostNickname: '방장',
        roomName: '금요일 파티',
      );
      final repository = ChoseongRepository(firestore: firestore);
      await repository.startGame(
        code: code,
        totalRounds: 2,
        guessTimeLimitSec: 20,
        wordPool: ['사과'],
      );
      await repository.resolveRound(code);
      await repository.startNextRound(code);
      await repository.resolveRound(code);

      final history = await repository.watchHistory(code).first;

      expect(history.map((r) => r.roundIndex), [1, 2]);
    });
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/choseong_repository_test.dart
```

Expected: FAIL (`choseong_repository.dart`가 아직 없어 컴파일 에러)

- [ ] **Step 3: `choseong_repository.dart` 구현**

`lib/src/game/choseong_repository.dart` 생성:

```dart
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../room/room.dart';
import 'choseong_round.dart';
import 'default_choseong_words.dart';
import 'round_result.dart';

const choseongPenaltyText = '초성 실패! 한 잔 마시기';

class ChoseongRepository {
  ChoseongRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  DocumentReference<Map<String, dynamic>> _roomRef(String code) =>
      _firestore.collection('rooms').doc(code);

  DocumentReference<Map<String, dynamic>> _gameRef(String code) =>
      _roomRef(code).collection('game').doc('current');

  CollectionReference<Map<String, dynamic>> _guessesRef(String code) =>
      _gameRef(code).collection('guesses');

  CollectionReference<Map<String, dynamic>> _historyRef(String code) =>
      _gameRef(code).collection('history');

  Future<void> _clearCollection(CollectionReference<Map<String, dynamic>> ref) async {
    final snapshot = await ref.get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> startGame({
    required String code,
    required int totalRounds,
    required int guessTimeLimitSec,
    List<String>? wordPool,
  }) async {
    final pool = wordPool ?? defaultChoseongWords;
    final word = pool[_random.nextInt(pool.length)];

    await _clearCollection(_historyRef(code));
    await _clearCollection(_guessesRef(code));

    final batch = _firestore.batch();
    batch.set(_gameRef(code), {
      'gameType': 'choseong',
      'roundIndex': 1,
      'totalRounds': totalRounds,
      'guessTimeLimitSec': guessTimeLimitSec,
      'phase': ChoseongPhase.guessing.name,
      'word': word,
      'wordPool': pool,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: guessTimeLimitSec))),
    });
    batch.update(_roomRef(code), {
      'status': RoomStatus.playing.name,
      'selectedGameType': 'choseong',
    });
    await batch.commit();
  }

  Future<bool> submitGuess({
    required String code,
    required String uid,
    required String guessText,
  }) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return false;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != ChoseongPhase.guessing.name) return false;

    final actualWord = gameData['word'] as String;
    final isCorrect = guessText.trim() == actualWord;
    if (isCorrect) {
      await _guessesRef(code).doc(uid).set({'solved': true});
    }
    return isCorrect;
  }

  Future<void> resolveRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    if (!gameSnapshot.exists) return;
    final gameData = gameSnapshot.data()!;
    if (gameData['phase'] != ChoseongPhase.guessing.name) return;

    final participantsSnapshot = await _roomRef(code).collection('participants').get();
    final guessesSnapshot = await _guessesRef(code).get();
    final solvedUids = guessesSnapshot.docs.map((d) => d.id).toSet();

    final nicknameByUid = {
      for (final doc in participantsSnapshot.docs) doc.id: doc.data()['nickname'] as String,
    };
    final results = [
      for (final doc in participantsSnapshot.docs)
        if (!solvedUids.contains(doc.id))
          {
            'uid': doc.id,
            'nickname': nicknameByUid[doc.id] ?? '',
            'missionText': choseongPenaltyText,
          },
    ];

    final batch = _firestore.batch();
    batch.update(_gameRef(code), {'phase': ChoseongPhase.revealed.name});
    batch.set(_historyRef(code).doc('${gameData['roundIndex']}'), {
      'roundIndex': gameData['roundIndex'],
      'results': results,
      'completedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> startNextRound(String code) async {
    final gameSnapshot = await _gameRef(code).get();
    final gameData = gameSnapshot.data()!;
    final nextRoundIndex = (gameData['roundIndex'] as int) + 1;
    final guessTimeLimitSec = gameData['guessTimeLimitSec'] as int;
    final wordPool =
        (gameData['wordPool'] as List<dynamic>?)?.cast<String>() ?? defaultChoseongWords;

    await _clearCollection(_guessesRef(code));
    final word = wordPool[_random.nextInt(wordPool.length)];

    await _gameRef(code).update({
      'roundIndex': nextRoundIndex,
      'phase': ChoseongPhase.guessing.name,
      'word': word,
      'roundEndsAt':
          Timestamp.fromDate(DateTime.now().add(Duration(seconds: guessTimeLimitSec))),
    });
  }

  Stream<ChoseongRound?> watchChoseongRound(String code) {
    return _gameRef(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return ChoseongRound.fromMap(snapshot.data()!);
    });
  }

  Stream<Set<String>> watchSolvedUids(String code) {
    return _guessesRef(code)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((d) => d.id).toSet());
  }

  Stream<List<RoundResult>> watchHistory(String code) {
    return _historyRef(code).orderBy('roundIndex').snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => RoundResult.fromMap(doc.id, doc.data())).toList(),
        );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/choseong_repository_test.dart
```

Expected: PASS

- [ ] **Step 5: `choseong_providers.dart` 작성**

`lib/src/game/choseong_providers.dart` 생성:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import 'choseong_repository.dart';
import 'choseong_round.dart';
import 'round_result.dart';

final choseongRepositoryProvider = Provider<ChoseongRepository>((ref) {
  return ChoseongRepository(firestore: ref.watch(firestoreProvider));
});

final choseongRoundProvider = StreamProvider.family<ChoseongRound?, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchChoseongRound(code);
});

final choseongSolvedUidsProvider = StreamProvider.family<Set<String>, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchSolvedUids(code);
});

final choseongHistoryProvider = StreamProvider.family<List<RoundResult>, String>((ref, code) {
  return ref.watch(choseongRepositoryProvider).watchHistory(code);
});
```

이 파일은 기존 `gameProviders`/`rouletteProviders`와 동일한 얇은 배선(wiring) 파일이라 별도 테스트는 만들지 않는다(다음 태스크들의 위젯 테스트에서 간접적으로 검증된다).

- [ ] **Step 6: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 7: 커밋**

```bash
git add lib/src/game/choseong_repository.dart lib/src/game/choseong_providers.dart test/src/game/choseong_repository_test.dart
git commit -m "feat: add ChoseongRepository and Riverpod providers"
```

---

### Task 5: `MissionChecklist` 일반화 + `ChoseongSettingsScreen`

**Files:**
- Modify: `lib/src/game/mission_checklist.dart`
- Create: `lib/src/game/choseong_settings_screen.dart`
- Test: `test/src/game/choseong_settings_screen_test.dart`

**Interfaces:**
- Consumes: `choseongRepositoryProvider`(Task 4), `defaultChoseongWords`(Task 1), `roomLobbyRouteName`(기존, `lib/src/room/room_lobby_screen.dart`), `roomRepositoryProvider`/`roomProvider`(기존, `lib/src/room/room_providers.dart`)
- Produces: `class ChoseongSettingsScreen({required String code})`, `MissionChecklist`의 `title`/`hintText` 파라미터(기본값은 기존 문구와 동일해 기존 호출부는 변경 불필요)

- [ ] **Step 1: `MissionChecklist`에 `title`/`hintText` 파라미터 추가**

`lib/src/game/mission_checklist.dart`에서 다음 코드를:

```dart
class MissionChecklist extends StatelessWidget {
  const MissionChecklist({
    required this.allMissions,
    required this.customMissions,
    required this.selectedMissions,
    required this.onToggle,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onRemoveCustomMission,
    required this.customMissionController,
    required this.onAddCustomMission,
    super.key,
  });

  final List<String> allMissions;
  final List<String> customMissions;
  final Set<String> selectedMissions;
  final void Function(String mission, bool checked) onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final void Function(String mission) onRemoveCustomMission;
  final TextEditingController customMissionController;
  final VoidCallback onAddCustomMission;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Text('미션 선택'),
            const Spacer(),
            TextButton(onPressed: onSelectAll, child: const Text('전체 선택')),
            TextButton(onPressed: onDeselectAll, child: const Text('전체 취소')),
          ],
        ),
```

다음으로 교체:

```dart
class MissionChecklist extends StatelessWidget {
  const MissionChecklist({
    required this.allMissions,
    required this.customMissions,
    required this.selectedMissions,
    required this.onToggle,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onRemoveCustomMission,
    required this.customMissionController,
    required this.onAddCustomMission,
    this.title = '미션 선택',
    this.hintText = '새 미션 문구',
    super.key,
  });

  final List<String> allMissions;
  final List<String> customMissions;
  final Set<String> selectedMissions;
  final void Function(String mission, bool checked) onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final void Function(String mission) onRemoveCustomMission;
  final TextEditingController customMissionController;
  final VoidCallback onAddCustomMission;
  final String title;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(title),
            const Spacer(),
            TextButton(onPressed: onSelectAll, child: const Text('전체 선택')),
            TextButton(onPressed: onDeselectAll, child: const Text('전체 취소')),
          ],
        ),
```

그리고 다음 코드를:

```dart
            Expanded(
              child: TextField(
                controller: customMissionController,
                decoration: const InputDecoration(labelText: '새 미션 문구'),
              ),
            ),
```

다음으로 교체:

```dart
            Expanded(
              child: TextField(
                controller: customMissionController,
                decoration: InputDecoration(labelText: hintText),
              ),
            ),
```

`title`/`hintText`는 기본값이 기존 문구와 동일하므로, `round_settings_screen.dart`/`roulette_settings_screen.dart`의 기존 `MissionChecklist` 호출부는 수정할 필요가 없다.

- [ ] **Step 2: 기존 테스트가 여전히 통과하는지 확인**

```bash
flutter test test/src/game/round_settings_screen_test.dart test/src/game/roulette_settings_screen_test.dart
```

Expected: PASS (기본값이 기존과 동일하므로 영향 없음)

- [ ] **Step 3: 실패하는 테스트 작성**

`test/src/game/choseong_settings_screen_test.dart` 생성:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/choseong_settings_screen.dart';
import 'package:drinking_game/src/game/default_choseong_words.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_lobby_screen.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpSettings(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required String code,
  }) {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: ChoseongSettingsScreen(code: code)),
      ),
    );
  }

  testWidgets('shows default values, the word checklist label, and starts the game',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('단어 선택'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 1);
    expect(gameSnapshot.get('guessTimeLimitSec'), 20);
  });

  testWidgets('increasing the round count changes the value passed to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('totalRounds'), 2);
  });

  testWidgets('all default words start checked and are all sent to startGame', (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final word in defaultChoseongWords) {
      final tile = tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, word),
      );
      expect(tile.value, isTrue);
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final wordPool = (gameSnapshot.get('wordPool') as List<dynamic>).cast<String>();
    expect(wordPool.toSet(), defaultChoseongWords.toSet());
  });

  testWidgets('adding a custom word saves it to the room and includes it checked',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '새 단어'), '삼겹살');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    expect(find.text('삼겹살'), findsOneWidget);
    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('customWords'), ['삼겹살']);

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    final wordPool = (gameSnapshot.get('wordPool') as List<dynamic>).cast<String>();
    expect(wordPool, contains('삼겹살'));
  });

  testWidgets('shows an error when no words are selected', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );

    await pumpSettings(tester, firestore: firestore, code: code);
    await tester.pumpAndSettle();

    for (final word in defaultChoseongWords) {
      await tester.tap(find.widgetWithText(CheckboxListTile, word));
      await tester.pump();
    }

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('단어를 하나 이상 선택해주세요.'), findsOneWidget);
  });

  testWidgets('starting the game pops all the way back to the named room-lobby route',
      (tester) async {
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(
          initialRoute: roomLobbyRouteName,
          routes: {
            roomLobbyRouteName: (_) => const Scaffold(body: Text('room-lobby-placeholder')),
          },
        ),
      ),
    );

    Navigator.of(tester.element(find.text('room-lobby-placeholder'))).push(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('category-placeholder'))),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('category-placeholder'))).push(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('type-placeholder'))),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('type-placeholder'))).push(
      MaterialPageRoute(builder: (_) => ChoseongSettingsScreen(code: code)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();

    expect(find.text('room-lobby-placeholder'), findsOneWidget);
    expect(find.text('category-placeholder'), findsNothing);
    expect(find.text('type-placeholder'), findsNothing);
  });
}
```

- [ ] **Step 4: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/choseong_settings_screen_test.dart
```

Expected: FAIL (`choseong_settings_screen.dart`가 아직 없어 컴파일 에러)

- [ ] **Step 5: `choseong_settings_screen.dart` 구현**

`lib/src/game/choseong_settings_screen.dart` 생성:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'choseong_providers.dart';
import 'default_choseong_words.dart';
import 'mission_checklist.dart';

class ChoseongSettingsScreen extends ConsumerStatefulWidget {
  const ChoseongSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<ChoseongSettingsScreen> createState() => _ChoseongSettingsScreenState();
}

class _ChoseongSettingsScreenState extends ConsumerState<ChoseongSettingsScreen> {
  int _totalRounds = 1;
  int _guessTimeLimitSec = 20;
  bool _isStarting = false;
  String? _errorMessage;
  final _customWordController = TextEditingController();
  final Set<String> _selectedWords = {};
  bool _selectionInitialized = false;

  @override
  void dispose() {
    _customWordController.dispose();
    super.dispose();
  }

  void _ensureSelectionInitialized(List<String>? customWords) {
    if (_selectionInitialized || customWords == null) return;
    _selectedWords
      ..addAll(defaultChoseongWords)
      ..addAll(customWords);
    _selectionInitialized = true;
  }

  Future<void> _addCustomWord() async {
    final text = _customWordController.text.trim();
    if (text.isEmpty) return;
    await ref.read(roomRepositoryProvider).addCustomWord(code: widget.code, word: text);
    setState(() {
      _selectedWords.add(text);
      _customWordController.clear();
    });
  }

  Future<void> _removeCustomWord(String text) async {
    await ref.read(roomRepositoryProvider).removeCustomWord(code: widget.code, word: text);
    setState(() {
      _selectedWords.remove(text);
    });
  }

  Future<void> _start() async {
    if (_selectedWords.isEmpty) {
      setState(() => _errorMessage = '단어를 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(choseongRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            guessTimeLimitSec: _guessTimeLimitSec,
            wordPool: _selectedWords.toList(),
          );
      if (mounted) Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
    } catch (e) {
      debugPrint('ChoseongSettingsScreen startGame error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.code)).value;
    _ensureSelectionInitialized(room?.customWords);
    final customWords = room?.customWords ?? const <String>[];
    final allWords = [...customWords, ...defaultChoseongWords];

    return Scaffold(
      appBar: AppBar(title: const Text('훈민정음 설정')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('라운드 수'),
                const Spacer(),
                IconButton(
                  onPressed: _totalRounds > 1 ? () => setState(() => _totalRounds--) : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('$_totalRounds'),
                IconButton(
                  onPressed: () => setState(() => _totalRounds++),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Row(
              children: [
                const Text('제한시간(초)'),
                Expanded(
                  child: Slider(
                    value: _guessTimeLimitSec.toDouble(),
                    min: 10,
                    max: 30,
                    divisions: 20,
                    label: '$_guessTimeLimitSec',
                    onChanged: (value) => setState(() => _guessTimeLimitSec = value.round()),
                  ),
                ),
                Text('$_guessTimeLimitSec'),
              ],
            ),
            Expanded(
              child: MissionChecklist(
                allMissions: allWords,
                customMissions: customWords,
                selectedMissions: _selectedWords,
                onToggle: (word, checked) => setState(() {
                  if (checked) {
                    _selectedWords.add(word);
                  } else {
                    _selectedWords.remove(word);
                  }
                }),
                onSelectAll: () => setState(() => _selectedWords.addAll(allWords)),
                onDeselectAll: () => setState(() => _selectedWords.clear()),
                onRemoveCustomMission: _removeCustomWord,
                customMissionController: _customWordController,
                onAddCustomMission: _addCustomWord,
                title: '단어 선택',
                hintText: '새 단어',
              ),
            ),
            const SizedBox(height: 24),
            if (_isStarting)
              const CircularProgressIndicator()
            else
              ElevatedButton(onPressed: _start, child: const Text('시작')),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/choseong_settings_screen_test.dart
```

Expected: PASS

- [ ] **Step 7: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/mission_checklist.dart lib/src/game/choseong_settings_screen.dart test/src/game/choseong_settings_screen_test.dart
git commit -m "feat: generalize MissionChecklist and add ChoseongSettingsScreen"
```

---

### Task 6: `ChoseongScreen` (진행 중 / 결과 공개)

**Files:**
- Create: `lib/src/game/choseong_screen.dart`
- Test: `test/src/game/choseong_screen_test.dart`

**Interfaces:**
- Consumes: `choseongRoundProvider`/`choseongSolvedUidsProvider`/`choseongHistoryProvider`/`choseongRepositoryProvider`(Task 4), `choseongOf`(Task 1), `roomParticipantsProvider`/`roomProvider`/`roomRepositoryProvider`(기존, `lib/src/room/room_providers.dart`), `MissionEntry`(기존, `lib/src/game/round_result.dart`)
- Produces: `class ChoseongScreen({required String code, required bool isHost})`

- [ ] **Step 1: 실패하는 테스트 작성**

`test/src/game/choseong_screen_test.dart` 생성:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpChoseong(
    WidgetTester tester, {
    required FakeFirebaseFirestore firestore,
    required MockFirebaseAuth firebaseAuth,
    required String code,
    required bool isHost,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: ChoseongScreen(code: code, isHost: isHost)),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
  }

  Future<void> expireRoundNow(FakeFirebaseFirestore firestore, String code) {
    return firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .update({
      'roundEndsAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(seconds: 1))),
    });
  }

  testWidgets('guessing phase shows the choseong of the word and a guess input', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );

    expect(find.text('ㅅㄱ'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsOneWidget);
  });

  testWidgets(
      'submitting the correct guess shows a checkmark and hides the input for that participant',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '사과');
    await tester.tap(find.text('제출'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('정답을 맞혔습니다! 다른 사람을 기다려주세요.'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsNothing);
  });

  testWidgets('submitting a wrong guess shows a snackbar and keeps the input available',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '바나나');
    await tester.tap(find.text('제출'));
    await tester.pump();

    expect(find.text('오답입니다'), findsOneWidget);
    expect(find.widgetWithText(TextField, '정답 입력'), findsOneWidget);
  });

  testWidgets('host client auto-resolves the round once it has already expired', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );
    await expireRoundNow(firestore, code);

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
    expect(find.textContaining('결과'), findsOneWidget);
  });

  testWidgets(
      'revealed phase shows the answer and results, and lets the game selector return to the lobby',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = ChoseongRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
      wordPool: ['사과'],
    );
    await repository.resolveRound(code);

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.pumpAndSettle();

    expect(find.text('정답: 사과'), findsOneWidget);
    expect(find.text('방장'), findsOneWidget);
    expect(find.text('대기실로 돌아가기'), findsOneWidget);

    await tester.tap(find.text('대기실로 돌아가기'));
    await tester.pumpAndSettle();

    final roomSnapshot = await firestore.collection('rooms').doc(code).get();
    expect(roomSnapshot.get('status'), 'waiting');
  });

  testWidgets(
      'reveals shortly after every participant has solved it, even with plenty of time remaining',
      (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = ChoseongRepository(firestore: firestore);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 30,
      wordPool: ['사과'],
    );

    await pumpChoseong(
      tester,
      firestore: firestore,
      firebaseAuth: firebaseAuth,
      code: code,
      isHost: true,
    );
    await tester.enterText(find.widgetWithText(TextField, '정답 입력'), '사과');
    await tester.tap(find.text('제출'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final gameSnapshot = await firestore
        .collection('rooms')
        .doc(code)
        .collection('game')
        .doc('current')
        .get();
    expect(gameSnapshot.get('phase'), 'revealed');
  });
}
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/choseong_screen_test.dart
```

Expected: FAIL (`choseong_screen.dart`가 아직 없어 컴파일 에러)

- [ ] **Step 3: `choseong_screen.dart` 구현**

`lib/src/game/choseong_screen.dart` 생성:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../room/participant.dart';
import '../room/room.dart';
import '../room/room_providers.dart';
import 'choseong_providers.dart';
import 'choseong_round.dart';
import 'choseong_word.dart';
import 'round_result.dart';

class ChoseongScreen extends ConsumerStatefulWidget {
  const ChoseongScreen({required this.code, required this.isHost, super.key});

  final String code;
  final bool isHost;

  @override
  ConsumerState<ChoseongScreen> createState() => _ChoseongScreenState();
}

class _ChoseongScreenState extends ConsumerState<ChoseongScreen> {
  Timer? _resolveTimer;
  bool _resolveAttempted = false;
  int? _ticksSinceAllSolved;

  @override
  void dispose() {
    _resolveTimer?.cancel();
    super.dispose();
  }

  void _scheduleResolveCheck(ChoseongRound round) {
    _resolveTimer?.cancel();
    _resolveAttempted = false;
    _ticksSinceAllSolved = null;
    _resolveTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_resolveAttempted) return;

      if (_ticksSinceAllSolved != null) {
        _ticksSinceAllSolved = _ticksSinceAllSolved! + 1;
        if (_ticksSinceAllSolved! >= 2) {
          _resolveAttempted = true;
          ref.read(choseongRepositoryProvider).resolveRound(widget.code);
          return;
        }
      }

      final now = DateTime.now();
      if (now.isBefore(round.roundEndsAt)) return;
      final graceDeadline = round.roundEndsAt.add(const Duration(seconds: 8));
      final shouldAttempt = widget.isHost || now.isAfter(graceDeadline);
      if (shouldAttempt) {
        _resolveAttempted = true;
        ref.read(choseongRepositoryProvider).resolveRound(widget.code);
      }
    });
  }

  void _onProgressUpdated(int participantCount, int solvedCount) {
    final allSolved = participantCount > 0 && solvedCount >= participantCount;
    if (allSolved) {
      _ticksSinceAllSolved ??= 0;
    } else {
      _ticksSinceAllSolved = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roundAsync = ref.watch(choseongRoundProvider(widget.code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';

    ref.listen(choseongRoundProvider(widget.code), (previous, next) {
      final round = next.value;
      if (round != null && round.phase == ChoseongPhase.guessing) {
        _scheduleResolveCheck(round);
      } else {
        _resolveTimer?.cancel();
      }
    });

    ref.listen(choseongSolvedUidsProvider(widget.code), (previous, next) {
      final solvedUids = next.value;
      if (solvedUids == null) return;
      final participants = ref.read(roomParticipantsProvider(widget.code)).value ?? const [];
      _onProgressUpdated(participants.length, solvedUids.length);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('훈민정음'),
        actions: [
          if (widget.isHost)
            TextButton(
              onPressed: () => ref
                  .read(roomRepositoryProvider)
                  .updateStatus(code: widget.code, status: RoomStatus.waiting),
              child: const Text('게임 종료', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: roundAsync.when(
        data: (round) {
          if (round == null) return const Center(child: CircularProgressIndicator());
          if (round.phase == ChoseongPhase.guessing) {
            return _GuessingView(code: widget.code, round: round, myUid: myUid);
          }
          return _RevealedView(code: widget.code, round: round);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) {
          debugPrint('ChoseongScreen error: $error');
          return Center(child: Text('오류: $error'));
        },
      ),
    );
  }
}

class _GuessingView extends ConsumerStatefulWidget {
  const _GuessingView({required this.code, required this.round, required this.myUid});

  final String code;
  final ChoseongRound round;
  final String myUid;

  @override
  ConsumerState<_GuessingView> createState() => _GuessingViewState();
}

class _GuessingViewState extends ConsumerState<_GuessingView> {
  Timer? _ticker;
  final _guessController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final guess = _guessController.text;
    if (guess.trim().isEmpty) return;
    final isCorrect = await ref.read(choseongRepositoryProvider).submitGuess(
          code: widget.code,
          uid: widget.myUid,
          guessText: guess,
        );
    if (!mounted) return;
    if (isCorrect) {
      _guessController.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('오답입니다')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final participantsAsync = ref.watch(roomParticipantsProvider(widget.code));
    final solvedUidsAsync = ref.watch(choseongSolvedUidsProvider(widget.code));
    final participants = participantsAsync.value ?? const <Participant>[];
    final solvedUids = solvedUidsAsync.value ?? const <String>{};
    final remaining = widget.round.roundEndsAt.difference(DateTime.now()).inSeconds;
    final mySolved = solvedUids.contains(widget.myUid);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text('남은 시간: ${remaining > 0 ? remaining : 0}초'),
          const SizedBox(height: 24),
          Text(
            choseongOf(widget.round.word),
            style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          if (!mySolved)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _guessController,
                    decoration: const InputDecoration(labelText: '정답 입력'),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                TextButton(onPressed: _submit, child: const Text('제출')),
              ],
            )
          else
            const Text('정답을 맞혔습니다! 다른 사람을 기다려주세요.'),
          const SizedBox(height: 24),
          Expanded(
            child: ListView(
              children: [
                for (final participant in participants)
                  ListTile(
                    title: Text(participant.nickname),
                    trailing: solvedUids.contains(participant.uid)
                        ? const Icon(Icons.check, color: Colors.green)
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevealedView extends ConsumerWidget {
  const _RevealedView({required this.code, required this.round});

  final String code;
  final ChoseongRound round;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(choseongHistoryProvider(code));
    final myUid = ref.watch(authStateChangesProvider).value?.uid ?? '';
    final isGameSelector = ref.watch(roomProvider(code)).value?.gameSelectorUid == myUid;
    final isLastRound = round.roundIndex >= round.totalRounds;

    return historyAsync.when(
      data: (history) {
        final matches = history.where((r) => r.roundIndex == round.roundIndex).toList();
        final entries = matches.isEmpty ? const <MissionEntry>[] : matches.first.entries;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text('정답: ${round.word}'),
                  Text('라운드 ${round.roundIndex} 결과'),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final entry in entries)
                    ListTile(title: Text(entry.nickname), subtitle: Text(entry.missionText)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: isGameSelector
                  ? ElevatedButton(
                      onPressed: () => isLastRound
                          ? ref
                              .read(roomRepositoryProvider)
                              .updateStatus(code: code, status: RoomStatus.waiting)
                          : ref.read(choseongRepositoryProvider).startNextRound(code),
                      child: Text(isLastRound ? '대기실로 돌아가기' : '다음 라운드'),
                    )
                  : const Text('게임선택자가 다음 단계를 진행할 때까지 기다려주세요.'),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) {
        debugPrint('ChoseongScreen history error: $error');
        return Center(child: Text('오류: $error'));
      },
    );
  }
}
```

- [ ] **Step 4: 테스트 통과 확인**

```bash
flutter test test/src/game/choseong_screen_test.dart
```

Expected: PASS

- [ ] **Step 5: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 6: 커밋**

```bash
git add lib/src/game/choseong_screen.dart test/src/game/choseong_screen_test.dart
git commit -m "feat: add ChoseongScreen (guessing and revealed views)"
```

---

### Task 7: 카탈로그/라우팅 등록

**Files:**
- Modify: `lib/src/game/game_catalog.dart`
- Modify: `lib/src/game/game_type_screen.dart`
- Modify: `lib/src/room/room_lobby_screen.dart`
- Modify: `test/src/game/game_catalog_test.dart`
- Modify: `test/src/game/game_type_screen_test.dart`
- Modify: `test/src/room/room_lobby_screen_test.dart`

**Interfaces:**
- Consumes: `ChoseongSettingsScreen`(Task 5), `ChoseongScreen`(Task 6), `ChoseongRepository`(Task 4)
- Produces: 없음(이 태스크가 최종 사용자 통합 지점 — 여기까지 끝나야 실제로 앱에서 훈민정음을 플레이할 수 있다)

- [ ] **Step 1: 실패하는 테스트로 교체**

`test/src/game/game_catalog_test.dart` 전체를 다음으로 교체:

```dart
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameCatalog has exactly 4 categories', () {
    expect(gameCatalog.length, 4);
    expect(gameCatalog.map((c) => c.id), [
      'cardGame',
      'talkGuess',
      'reaction',
      'roulette',
    ]);
  });

  test('cardGame, talkGuess, and roulette have available games', () {
    final cardGame = gameCatalog.firstWhere((c) => c.id == 'cardGame');
    expect(cardGame.label, '카드게임');
    expect(cardGame.hasAvailableGame, isTrue);
    expect(cardGame.gameTypes.single.id, 'cardDraw');
    expect(cardGame.gameTypes.single.label, '카드 뽑기');
    expect(cardGame.gameTypes.single.available, isTrue);

    final talkGuess = gameCatalog.firstWhere((c) => c.id == 'talkGuess');
    expect(talkGuess.label, '말하기·맞추기');
    expect(talkGuess.hasAvailableGame, isTrue);
    expect(talkGuess.gameTypes.single.id, 'choseong');
    expect(talkGuess.gameTypes.single.label, '훈민정음');
    expect(talkGuess.gameTypes.single.available, isTrue);

    final roulette = gameCatalog.firstWhere((c) => c.id == 'roulette');
    expect(roulette.label, '회전·룰렛배정');
    expect(roulette.hasAvailableGame, isTrue);
    expect(roulette.gameTypes.single.id, 'roulette');
    expect(roulette.gameTypes.single.label, '룰렛');
    expect(roulette.gameTypes.single.available, isTrue);

    for (final category in gameCatalog.where(
      (c) => c.id != 'cardGame' && c.id != 'talkGuess' && c.id != 'roulette',
    )) {
      expect(
        category.hasAvailableGame,
        isFalse,
        reason: '${category.id} should have no available games',
      );
    }
  });
}
```

`test/src/game/game_type_screen_test.dart`에서 다음 코드를:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
```

다음으로 교체:

```dart
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/choseong_settings_screen.dart';
import 'package:drinking_game/src/game/game_catalog.dart';
import 'package:drinking_game/src/game/game_type_screen.dart';
import 'package:drinking_game/src/game/roulette_settings_screen.dart';
import 'package:drinking_game/src/game/round_settings_screen.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
```

그리고 `test/src/game/game_type_screen_test.dart`의 마지막 `}`(파일 끝, `main()`을 닫는 `}`) 바로 앞에 추가:

```dart

  testWidgets('shows the game types in the talkGuess category', (tester) async {
    final category = gameCatalog.firstWhere((c) => c.id == 'talkGuess');
    await tester.pumpWidget(
      MaterialApp(home: GameTypeScreen(code: '123456', category: category)),
    );

    expect(find.text('훈민정음'), findsOneWidget);
  });

  testWidgets('tapping 훈민정음 opens the choseong settings screen', (tester) async {
    final firebaseAuth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'uid-host', displayName: 'Host'),
      signedIn: true,
    );
    final firestore = FakeFirebaseFirestore();
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final category = gameCatalog.firstWhere((c) => c.id == 'talkGuess');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(firebaseAuth),
          firestoreProvider.overrideWithValue(firestore),
        ],
        child: MaterialApp(home: GameTypeScreen(code: code, category: category)),
      ),
    );

    await tester.tap(find.text('훈민정음'));
    await tester.pumpAndSettle();

    expect(find.byType(ChoseongSettingsScreen), findsOneWidget);
  });
}
```

`test/src/room/room_lobby_screen_test.dart`에서 다음 코드를:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/game/game_category_screen.dart';
```

다음으로 교체:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drinking_game/src/auth/auth_providers.dart';
import 'package:drinking_game/src/game/card_draw_screen.dart';
import 'package:drinking_game/src/game/choseong_repository.dart';
import 'package:drinking_game/src/game/choseong_screen.dart';
import 'package:drinking_game/src/game/game_repository.dart';
import 'package:drinking_game/src/game/roulette_repository.dart';
import 'package:drinking_game/src/game/roulette_round.dart';
import 'package:drinking_game/src/game/roulette_screen.dart';
import 'package:drinking_game/src/game/round_history_screen.dart';
import 'package:drinking_game/src/game/game_category_screen.dart';
```

그리고 `test/src/room/room_lobby_screen_test.dart`에서 다음 코드를:

```dart
    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RouletteScreen), findsOneWidget);
  });
```

다음으로 교체:

```dart
    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(RouletteScreen), findsOneWidget);
  });

  testWidgets('playing status with choseong selectedGameType shows ChoseongScreen',
      (tester) async {
    final mockUser = MockUser(uid: 'uid-host', displayName: 'Host');
    final firebaseAuth = MockFirebaseAuth(mockUser: mockUser, signedIn: true);
    final firestore = FakeFirebaseFirestore();
    final repository = RoomRepository(firestore: firestore);
    final code = await repository.createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await ChoseongRepository(firestore: firestore).startGame(
      code: code,
      totalRounds: 1,
      guessTimeLimitSec: 20,
    );

    await pumpLobby(tester, firestore: firestore, firebaseAuth: firebaseAuth, code: code);

    expect(find.byType(ChoseongScreen), findsOneWidget);
  });
```

- [ ] **Step 2: 테스트 실행 후 실패 확인**

```bash
flutter test test/src/game/game_catalog_test.dart test/src/game/game_type_screen_test.dart test/src/room/room_lobby_screen_test.dart
```

Expected: FAIL (카탈로그에 `choseong`이 없고, 라우팅도 아직 없음)

- [ ] **Step 3: `game_catalog.dart` 수정**

`lib/src/game/game_catalog.dart`에서 다음 코드를:

```dart
  GameCategory(id: 'talkGuess', label: '말하기·맞추기', gameTypes: []),
```

다음으로 교체:

```dart
  GameCategory(
    id: 'talkGuess',
    label: '말하기·맞추기',
    gameTypes: [
      GameTypeInfo(id: 'choseong', label: '훈민정음', available: true),
    ],
  ),
```

- [ ] **Step 4: `game_type_screen.dart` 수정**

`lib/src/game/game_type_screen.dart`에서 다음 코드를:

```dart
import 'package:flutter/material.dart';

import '../game/round_settings_screen.dart';
import 'game_catalog.dart';
import 'roulette_settings_screen.dart';
```

다음으로 교체:

```dart
import 'package:flutter/material.dart';

import '../game/round_settings_screen.dart';
import 'choseong_settings_screen.dart';
import 'game_catalog.dart';
import 'roulette_settings_screen.dart';
```

그리고 다음 코드를:

```dart
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => gameType.id == 'roulette'
                              ? RouletteSettingsScreen(code: code)
                              : RoundSettingsScreen(code: code),
                        ),
                      );
                    }
                  : null,
```

다음으로 교체:

```dart
              onTap: gameType.available
                  ? () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) {
                            if (gameType.id == 'roulette') {
                              return RouletteSettingsScreen(code: code);
                            }
                            if (gameType.id == 'choseong') {
                              return ChoseongSettingsScreen(code: code);
                            }
                            return RoundSettingsScreen(code: code);
                          },
                        ),
                      );
                    }
                  : null,
```

- [ ] **Step 5: `room_lobby_screen.dart` 수정**

`lib/src/room/room_lobby_screen.dart`에서 다음 코드를:

```dart
import '../auth/auth_providers.dart';
import '../game/card_draw_screen.dart';
import '../game/roulette_screen.dart';
import '../game/round_history_screen.dart';
import '../game/game_category_screen.dart';
```

다음으로 교체:

```dart
import '../auth/auth_providers.dart';
import '../game/card_draw_screen.dart';
import '../game/choseong_screen.dart';
import '../game/roulette_screen.dart';
import '../game/round_history_screen.dart';
import '../game/game_category_screen.dart';
```

그리고 다음 코드를:

```dart
          if (room.status == RoomStatus.playing) {
            if (room.selectedGameType == 'roulette') {
              return RouletteScreen(code: widget.code, isHost: room.isHost(myUid));
            }
            return CardDrawScreen(code: widget.code, isHost: room.isHost(myUid));
          }
```

다음으로 교체:

```dart
          if (room.status == RoomStatus.playing) {
            if (room.selectedGameType == 'roulette') {
              return RouletteScreen(code: widget.code, isHost: room.isHost(myUid));
            }
            if (room.selectedGameType == 'choseong') {
              return ChoseongScreen(code: widget.code, isHost: room.isHost(myUid));
            }
            return CardDrawScreen(code: widget.code, isHost: room.isHost(myUid));
          }
```

- [ ] **Step 6: 테스트 통과 확인**

```bash
flutter test test/src/game/game_catalog_test.dart test/src/game/game_type_screen_test.dart test/src/room/room_lobby_screen_test.dart
```

Expected: PASS

- [ ] **Step 7: 전체 테스트 스위트 실행 및 정적 분석**

```bash
flutter test
flutter analyze
```

Expected: 모든 테스트 PASS, 새로운 경고 없음

- [ ] **Step 8: 커밋**

```bash
git add lib/src/game/game_catalog.dart lib/src/game/game_type_screen.dart lib/src/room/room_lobby_screen.dart test/src/game/game_catalog_test.dart test/src/game/game_type_screen_test.dart test/src/room/room_lobby_screen_test.dart
git commit -m "feat: register 훈민정음 in the game catalog and wire up routing"
```

---

### Task 8: 수동 검증 (실제 브라우저)

> ⚠️ 이 작업은 사람이 직접 수행해야 합니다.

**Files:** 없음 (검증 전용)

- [ ] **Step 1: 전체 테스트 & 정적 분석**

```bash
flutter test
flutter analyze
```

- [ ] **Step 2: 웹으로 실행**

```bash
flutter run -d chrome
```

- [ ] **Step 3: 확인**

브라우저 탭 2개(또는 시크릿 창)로 같은 방에 호스트와 참가자로 각각 들어간다. 호스트가 "게임 시작 → 말하기·맞추기 → 훈민정음"을 선택하고 단어를 골라 시작한다. 호스트/참가자 양쪽 모두 즉시 초성 문제 화면을 볼 수 있는지 확인한다(게임 선택자가 화면을 못 보는 문제가 재발하지 않았는지 특히 주의). 한쪽에서 오답을 입력해 재시도가 되는지, 정답을 맞히면 다른 참가자 화면에서 체크 표시가 실시간으로 뜨는지 확인한다. 제한시간이 끝나면 정답을 맞히지 못한 사람에게 "초성 실패! 한 잔 마시기"가 부여되는지, 결과 화면에서 정답 단어가 공개되는지 확인한다. "다음 라운드"/"대기실로 돌아가기"가 정상 동작하는지 확인한다. 커스텀 단어 추가/삭제도 설정 화면에서 확인한다.

---

## 다음 계획 (범위 밖)

- 카드뽑기 카드 공개 뒤집기 애니메이션, 훈민정음 정답 공개 애니메이션
- 반응형 웹 레이아웃, 가독성(글씨/버튼 크기) 개선
- 정답 유사도 판정(오타 허용), 서버 측 정답 검증
