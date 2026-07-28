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
