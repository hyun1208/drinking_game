import 'package:drinking_game/src/game/game_providers.dart';
import 'package:drinking_game/src/game/game_round.dart';
import 'package:drinking_game/src/profile/profile_providers.dart';
import 'package:drinking_game/src/room/room_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gameRoundProvider emits the started round', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await container.read(gameRepositoryProvider).startGame(
          code: code,
          totalRounds: 1,
          pickTimeLimitSec: 20,
          allowDuplicateMissions: true,
        );

    final subscription = container.listen(gameRoundProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final round = await container.read(gameRoundProvider(code).future);

    expect(round?.phase, GamePhase.picking);
  });

  test('gameCardsProvider emits the dealt cards', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    await container.read(gameRepositoryProvider).startGame(
          code: code,
          totalRounds: 1,
          pickTimeLimitSec: 20,
          allowDuplicateMissions: true,
        );

    final subscription = container.listen(gameCardsProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final cards = await container.read(gameCardsProvider(code).future);

    expect(cards, hasLength(1));
  });

  test('gameHistoryProvider emits round results', () async {
    final firestore = FakeFirebaseFirestore();
    final container = ProviderContainer(
      overrides: [firestoreProvider.overrideWithValue(firestore)],
    );
    addTearDown(container.dispose);
    final code = await RoomRepository(firestore: firestore).createRoom(
      hostUid: 'uid-host',
      hostNickname: '방장',
      roomName: '금요일 파티',
    );
    final repository = container.read(gameRepositoryProvider);
    await repository.startGame(
      code: code,
      totalRounds: 1,
      pickTimeLimitSec: 20,
      allowDuplicateMissions: true,
    );
    await repository.resolveRound(code);

    final subscription = container.listen(gameHistoryProvider(code), (_, __) {});
    addTearDown(subscription.close);

    final history = await container.read(gameHistoryProvider(code).future);

    expect(history, hasLength(1));
  });
}
