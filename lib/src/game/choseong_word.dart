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
