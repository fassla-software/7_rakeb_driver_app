/// Arabic letters and the digit pairs printed on an Egyptian national ID.
///
/// The card writes numbers as Arabic-Indic digits. A Latin OCR pass writes
/// the same numbers as 0-9. Each pair below is the same value.
class ArabicGlyphMap {
  static const String letters = 'ءآأؤإئابةتثجحخدذرزسشصضطظعغفقكلمنهوىي';

  static const String westernDigits = '0123456789';
  static const String arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const String easternDigits = '۰۱۲۳۴۵۶۷۸۹';

  /// 0↔٠↔۰ through 9↔٩↔۹.
  static const Map<String, String> digitToWestern = {
    '0': '0', '1': '1', '2': '2', '3': '3', '4': '4',
    '5': '5', '6': '6', '7': '7', '8': '8', '9': '9',
    '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
    '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
    '۰': '0', '۱': '1', '۲': '2', '۳': '3', '۴': '4',
    '۵': '5', '۶': '6', '۷': '7', '۸': '8', '۹': '9',
  };

  static const String letterWhitelist = '$letters ';
  static const String digitWhitelist = '$westernDigits$arabicIndicDigits$easternDigits ';
  static const String dateWhitelist =
      '$letters$westernDigits$arabicIndicDigits$easternDigits /-';

  static String toArabicIndic(String western) {
    return western.split('').map((char) {
      final int? digit = int.tryParse(char);
      if (digit == null || digit < 0 || digit > 9) return char;
      return arabicIndicDigits[digit];
    }).join();
  }

  /// Keeps Arabic letters, spaces, and the dash used in "مركز - الفيوم".
  static String arabicLine(String raw) {
    final String cleaned = raw
        .replaceAll(RegExp(r'[^\u0621-\u064A\u0671\-\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned;
  }

  /// Digits on one line, in either script, joined in the order they appear.
  static String collectWesternDigits(String raw) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in raw.runes) {
      final String? digit = digitToWestern[String.fromCharCode(rune)];
      if (digit != null) buffer.write(digit);
    }
    return buffer.toString();
  }

  /// Replaces Arabic-Indic and Eastern digits and leaves every other
  /// character where it is, so a date like ٢٠٣٢/١٢/٣١ stays parseable.
  static String normalizeDigits(String input) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in input.runes) {
      final String char = String.fromCharCode(rune);
      buffer.write(digitToWestern[char] ?? char);
    }
    return buffer.toString();
  }
}
