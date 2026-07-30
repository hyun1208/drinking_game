import 'package:drinking_game/src/game/turn_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nextTurnUid wraps around', () {
    expect(nextTurnUid(order: ['a', 'b', 'c'], currentUid: 'c'), 'a');
    expect(nextTurnUid(order: ['a', 'b', 'c'], currentUid: 'a'), 'b');
  });

  test('neighborUids returns both sides', () {
    expect(neighborUids(order: ['a', 'b', 'c'], uid: 'b'), ['a', 'c']);
  });
}
