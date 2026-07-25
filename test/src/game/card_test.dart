import 'package:drinking_game/src/game/card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromMap parses a Firestore document map into a GameCard', () {
    final card = GameCard.fromMap('card-1', {
      'designId': 'design1',
      'missionText': '한 잔 마시기',
      'pickedByUid': 'uid-1',
    });

    expect(card.id, 'card-1');
    expect(card.designId, 'design1');
    expect(card.missionText, '한 잔 마시기');
    expect(card.pickedByUid, 'uid-1');
  });

  test('fromMap allows a null pickedByUid', () {
    final card = GameCard.fromMap('card-1', {
      'designId': 'design1',
      'missionText': '한 잔 마시기',
      'pickedByUid': null,
    });

    expect(card.pickedByUid, isNull);
  });
}
