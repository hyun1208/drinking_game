import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'participant.dart';
import 'room.dart';
import 'room_password.dart';

class RoomNotFoundException implements Exception {
  RoomNotFoundException(this.code);

  final String code;

  @override
  String toString() => '방을 찾을 수 없습니다: $code';
}

class RoomNotJoinableException implements Exception {
  RoomNotJoinableException(this.code);

  final String code;

  @override
  String toString() => '참가할 수 없는 방입니다: $code';
}

class RoomPasswordIncorrectException implements Exception {
  RoomPasswordIncorrectException(this.code);

  final String code;

  @override
  String toString() => '비밀번호가 올바르지 않습니다: $code';
}

class RoomRepository {
  RoomRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  final FirebaseFirestore _firestore;
  final Random _random = Random();

  CollectionReference<Map<String, dynamic>> get _rooms => _firestore.collection('rooms');

  String _generateCode() => (_random.nextInt(900000) + 100000).toString();

  Future<String> _generateUniqueCode() async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = _generateCode();
      final snapshot = await _rooms.doc(code).get();
      if (!snapshot.exists) return code;
    }
    throw StateError('방 코드 생성에 실패했습니다. 다시 시도해주세요.');
  }

  Future<String> createRoom({
    required String hostUid,
    required String hostNickname,
    required String roomName,
    String? password,
  }) async {
    final code = await _generateUniqueCode();
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.set(roomRef, {
      'hostUid': hostUid,
      'code': code,
      'roomName': roomName,
      'status': RoomStatus.waiting.name,
      'selectedGameType': 'cardDraw',
      'gameSelectorUid': hostUid,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActivityAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1))),
      'roundSettings': {'totalRounds': 1, 'pickTimeLimitSec': 20},
      'password': RoomPassword.hashOrNull(password),
      'customMissions': <String>[],
      'customWords': <String>[],
    });
    batch.set(roomRef.collection('participants').doc(hostUid), {
      'nickname': hostNickname,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return code;
  }

  Future<void> joinRoom({
    required String code,
    required String uid,
    required String nickname,
    String? password,
  }) async {
    final roomRef = _rooms.doc(code);
    final snapshot = await roomRef.get();
    if (!snapshot.exists) {
      throw RoomNotFoundException(code);
    }
    if (snapshot.get('status') != RoomStatus.waiting.name) {
      throw RoomNotJoinableException(code);
    }
    final storedPassword = snapshot.get('password') as String?;
    if (!RoomPassword.matches(storedPassword, password)) {
      throw RoomPasswordIncorrectException(code);
    }

    final batch = _firestore.batch();
    batch.set(roomRef.collection('participants').doc(uid), {
      'nickname': nickname,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  void _touchActivity(WriteBatch batch, DocumentReference<Map<String, dynamic>> roomRef) {
    batch.update(roomRef, {
      'lastActivityAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 1))),
    });
  }

  Stream<Room?> watchRoom(String code) {
    return _rooms.doc(code).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return Room.fromMap(code, snapshot.data()!);
    });
  }

  Stream<List<Participant>> watchParticipants(String code) {
    // Sorted on the client because an orderBy('joinedAt') query drops documents
    // whose join time has not been written by the server yet.
    return _rooms.doc(code).collection('participants').snapshots().map((snapshot) {
      final participants =
          snapshot.docs.map((doc) => Participant.fromMap(doc.id, doc.data())).toList();
      participants.sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
      return participants;
    });
  }

  Stream<bool> watchIsParticipant(String code, String uid) {
    return _rooms.doc(code).collection('participants').doc(uid).snapshots().map(
          (snapshot) => snapshot.exists,
        );
  }

  Future<void> removeParticipant({required String code, required String uid}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.delete(roomRef.collection('participants').doc(uid));
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Future<void> updateStatus({required String code, required RoomStatus status}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.update(roomRef, {'status': status.name});
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Future<void> delegateGameSelector({required String code, required String gameSelectorUid}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.update(roomRef, {'gameSelectorUid': gameSelectorUid});
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Future<void> transferHost({required String code, required String newHostUid}) async {
    final roomRef = _rooms.doc(code);
    final batch = _firestore.batch();
    batch.update(roomRef, {'hostUid': newHostUid});
    _touchActivity(batch, roomRef);
    await batch.commit();
  }

  Stream<List<Room>> watchWaitingRooms() {
    return _rooms.where('status', isEqualTo: RoomStatus.waiting.name).snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => Room.fromMap(doc.id, doc.data())).toList(),
        );
  }

  Future<void> deleteRoom({required String code}) async {
    final roomRef = _rooms.doc(code);
    final participants = await roomRef.collection('participants').get();
    final gameRef = roomRef.collection('game').doc('current');
    final cards = await gameRef.collection('cards').get();
    final history = await gameRef.collection('history').get();
    final guesses = await gameRef.collection('guesses').get();

    final batch = _firestore.batch();
    for (final participant in participants.docs) {
      batch.delete(participant.reference);
    }
    for (final card in cards.docs) {
      batch.delete(card.reference);
    }
    for (final entry in history.docs) {
      batch.delete(entry.reference);
    }
    for (final guess in guesses.docs) {
      batch.delete(guess.reference);
    }
    batch.delete(gameRef);
    batch.delete(roomRef);
    await batch.commit();
  }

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

  static const _staleThreshold = Duration(minutes: 10);

  Future<void> touchLastSeen({required String code, required String uid}) async {
    await _rooms.doc(code).collection('participants').doc(uid).update({
      'lastSeenAt': FieldValue.serverTimestamp(),
    });
  }

  bool _isStale(QueryDocumentSnapshot<Map<String, dynamic>> participant) {
    final lastSeenAt = participant.data()['lastSeenAt'] as Timestamp?;
    if (lastSeenAt == null) return false;
    return DateTime.now().difference(lastSeenAt.toDate()) > _staleThreshold;
  }

  Future<void> pruneStaleParticipants({required String code}) async {
    final roomRef = _rooms.doc(code);
    final roomSnapshot = await roomRef.get();
    if (!roomSnapshot.exists) return;
    final hostUid = roomSnapshot.get('hostUid') as String;
    final gameSelectorUid = roomSnapshot.get('gameSelectorUid') as String;

    final participantsSnapshot = await roomRef.collection('participants').get();
    QueryDocumentSnapshot<Map<String, dynamic>>? hostParticipant;
    for (final doc in participantsSnapshot.docs) {
      if (doc.id == hostUid) {
        hostParticipant = doc;
        break;
      }
    }

    final hostIsStale = hostParticipant == null || _isStale(hostParticipant);
    if (hostIsStale) {
      await deleteRoom(code: code);
      return;
    }

    final staleDocs = participantsSnapshot.docs.where(_isStale).toList();
    if (staleDocs.isEmpty) return;

    final batch = _firestore.batch();
    for (final doc in staleDocs) {
      batch.delete(doc.reference);
    }
    if (staleDocs.any((doc) => doc.id == gameSelectorUid)) {
      batch.update(roomRef, {'gameSelectorUid': hostUid});
    }
    await batch.commit();
  }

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
