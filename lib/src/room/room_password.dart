import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Hashes room passwords for Firestore storage.
///
/// Format: `v1$<saltHex>$<sha256Hex>`
/// Legacy plaintext values are still accepted when verifying.
class RoomPassword {
  RoomPassword._();

  static const _prefix = 'v1';
  static const _saltBytes = 16;

  static String? hashOrNull(String? password) {
    if (password == null || password.isEmpty) return null;
    return hash(password);
  }

  static String hash(String password, {List<int>? salt}) {
    final saltBytes = salt ?? _randomSalt();
    final digest = sha256.convert([...saltBytes, ...utf8.encode(password)]);
    final saltHex = _toHex(saltBytes);
    return '$_prefix\$$saltHex\$${digest.toString()}';
  }

  /// Builds the same proof string the rules compare against `passwordHash`.
  static String proofForSaltHex(String password, String saltHex) {
    final salt = _fromHex(saltHex);
    if (salt == null) {
      throw FormatException('Invalid password salt hex: $saltHex');
    }
    return hash(password, salt: salt);
  }

  /// Splits a `v1$salt$hash` value into public salt + stored hash.
  static ({String saltHex, String passwordHash}) split(String hashed) {
    final parts = hashed.split('\$');
    if (parts.length != 3 || parts[0] != _prefix) {
      throw FormatException('Invalid room password hash: $hashed');
    }
    return (saltHex: parts[1], passwordHash: hashed);
  }

  static bool matches(String? stored, String? candidate) {
    if (stored == null || stored.isEmpty) {
      return candidate == null || candidate.isEmpty;
    }
    if (candidate == null || candidate.isEmpty) return false;

    if (_isHashed(stored)) {
      final parts = stored.split('\$');
      if (parts.length != 3) return false;
      final saltHex = parts[1];
      final expected = parts[2];
      final salt = _fromHex(saltHex);
      if (salt == null) return false;
      final actual = hash(candidate, salt: salt);
      return actual == '$_prefix\$$saltHex\$$expected';
    }

    // Legacy plaintext rooms created before hashing.
    return stored == candidate;
  }

  static bool _isHashed(String value) => value.startsWith('$_prefix\$');

  static List<int> _randomSalt() {
    final random = Random.secure();
    return List<int>.generate(_saltBytes, (_) => random.nextInt(256));
  }

  static String _toHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static List<int>? _fromHex(String hex) {
    if (hex.length.isOdd) return null;
    final out = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      final byte = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (byte == null) return null;
      out.add(byte);
    }
    return out;
  }
}
