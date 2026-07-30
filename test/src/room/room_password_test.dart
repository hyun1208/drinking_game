import 'package:drinking_game/src/room/room_password.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoomPassword', () {
    test('hash produces v1 salt+digest format', () {
      final hashed = RoomPassword.hash('secret');
      expect(hashed, startsWith('v1\$'));
      final parts = hashed.split('\$');
      expect(parts, hasLength(3));
      expect(parts[1].length, 32); // 16 bytes hex
      expect(parts[2].length, 64); // sha256 hex
    });

    test('matches verifies correct password', () {
      final hashed = RoomPassword.hash('1234');
      expect(RoomPassword.matches(hashed, '1234'), isTrue);
      expect(RoomPassword.matches(hashed, '0000'), isFalse);
      expect(RoomPassword.matches(hashed, null), isFalse);
    });

    test('matches accepts legacy plaintext', () {
      expect(RoomPassword.matches('plain', 'plain'), isTrue);
      expect(RoomPassword.matches('plain', 'other'), isFalse);
    });

    test('hashOrNull returns null for empty input', () {
      expect(RoomPassword.hashOrNull(null), isNull);
      expect(RoomPassword.hashOrNull(''), isNull);
      expect(RoomPassword.hashOrNull('x'), startsWith('v1\$'));
    });

    test('same password with different salts produces different hashes', () {
      final a = RoomPassword.hash('same', salt: List.filled(16, 1));
      final b = RoomPassword.hash('same', salt: List.filled(16, 2));
      expect(a, isNot(b));
      expect(RoomPassword.matches(a, 'same'), isTrue);
      expect(RoomPassword.matches(b, 'same'), isTrue);
    });
  });
}
