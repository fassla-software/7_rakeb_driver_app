class ExtractedField<T> {
  final T? value;
  final double confidence;
  final String source;

  const ExtractedField({
    required this.value,
    required this.confidence,
    this.source = '',
  });

  bool get isPresent => value != null;
}

class EgyptianIdFieldExtractor {
  static String normalizeDigits(String input) {
    const arabicIndic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const easternArabic = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var output = input;
    for (int i = 0; i < 10; i++) {
      output = output.replaceAll(arabicIndic[i], i.toString());
      output = output.replaceAll(easternArabic[i], i.toString());
    }
    return output;
  }

  static const List<String> _arabicIndicDigits = [
    '٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'
  ];

  static String toArabicIndicDigits(String input) {
    final normalized = normalizeDigits(input);
    return normalized.split('').map((char) {
      final digit = int.tryParse(char);
      return digit == null ? char : _arabicIndicDigits[digit];
    }).join();
  }

  static const Set<String> governorateCodes = {
    '01', '02', '03', '04',
    '11', '12', '13', '14', '15', '16', '17', '18', '19',
    '21', '22', '23', '24', '25', '26', '27', '28', '29',
    '31', '32', '33', '34', '35',
    '88',
  };

  static bool isPlausibleEgyptianNationalId(String id, {DateTime? now}) {
    if (!RegExp(r'^[23]\d{13}$').hasMatch(id)) return false;
    final int century = id[0] == '2' ? 1900 : 2000;
    final int year = century + int.parse(id.substring(1, 3));
    final int month = int.parse(id.substring(3, 5));
    final int day = int.parse(id.substring(5, 7));
    final DateTime? birth = calendarDate(year, month, day);
    if (birth == null) return false;
    final DateTime today = now ?? DateTime.now();
    if (birth.isAfter(DateTime(today.year, today.month, today.day))) {
      return false;
    }
    int age = today.year - birth.year;
    if (DateTime(today.year, birth.month, birth.day).isAfter(today)) {
      age -= 1;
    }
    return age >= 16 && age <= 80;
  }

  static DateTime? birthDateFromNationalId(String id, {DateTime? now}) {
    final digits = normalizeDigits(id).replaceAll(RegExp(r'\D'), '');
    if (!isPlausibleEgyptianNationalId(digits, now: now)) return null;
    final int century = digits[0] == '2' ? 1900 : 2000;
    final int year = century + int.parse(digits.substring(1, 3));
    final int month = int.parse(digits.substring(3, 5));
    final int day = int.parse(digits.substring(5, 7));
    return calendarDate(year, month, day);
  }

  static String? genderFromNationalId(String id) {
    final digits = normalizeDigits(id).replaceAll(RegExp(r'\D'), '');
    if (digits.length < 13) return null;
    final marker = int.tryParse(digits[12]);
    if (marker == null) return null;
    return marker.isOdd ? 'male' : 'female';
  }

  static String? genderFromText(String text) {
    final List<String> lines = text.split(RegExp(r'[\r\n]+'));
    for (int i = 0; i < lines.length; i++) {
      if (!lines[i].contains('نوع')) continue;
      final String window =
          i + 1 < lines.length ? '${lines[i]} ${lines[i + 1]}' : lines[i];
      final String? printed = _genderWord(window);
      if (printed != null) return printed;
    }
    return _genderWord(text);
  }

  static String? _genderWord(String text) {
    final String compact = text.replaceAll(RegExp(r'\s+'), '');
    if (compact.contains('أنثى') ||
        compact.contains('انثى') ||
        compact.contains('أنثي') ||
        compact.contains('انثي')) {
      return 'female';
    }
    if (RegExp(r'(^|[\s\n])ذكر([\s\n]|$)').hasMatch(text)) return 'male';
    return null;
  }

  static List<String> exactNationalIds(String text, {DateTime? now}) {
    final String normalized = normalizeDigits(text);
    final Set<String> ids = {};
    for (final match
        in RegExp(r'(?<!\d)[23]\d{13}(?!\d)').allMatches(normalized)) {
      final String candidate = match.group(0)!;
      if (isPlausibleEgyptianNationalId(candidate, now: now)) {
        ids.add(candidate);
      }
    }
    for (final match
        in RegExp(r'(?<!\d)[23](?:[ \t\-]\d|\d){13}(?!\d)')
            .allMatches(normalized)) {
      final String candidate = match.group(0)!.replaceAll(RegExp(r'\D'), '');
      if (candidate.length == 14 &&
          isPlausibleEgyptianNationalId(candidate, now: now)) {
        ids.add(candidate);
      }
    }
    for (final line in normalized.split(RegExp(r'[\r\n]+'))) {
      final String compact = line.replaceAll(RegExp(r'[^\d]'), '');
      if (compact.length == 14 &&
          isPlausibleEgyptianNationalId(compact, now: now)) {
        ids.add(compact);
      }
    }
    return ids.toList();
  }

  static DateTime? extractExpiryDate(String text, {DateTime? now}) {
    final List<DateTime> candidates = _extractDateCandidates(text);
    if (candidates.isEmpty) return null;
    final DateTime today = now ?? DateTime.now();
    final DateTime startOfToday = DateTime(today.year, today.month, today.day);
    final List<DateTime> future =
        candidates.where((date) => !date.isBefore(startOfToday)).toList();
    if (future.isEmpty) return null;
    future.sort();
    return future.last;
  }

  /// Extracts issue date (past/present date <= today, excluding birthDate & expiryDate).
  static DateTime? extractIssueDate(
    String text, {
    DateTime? birthDate,
    DateTime? expiryDate,
    DateTime? now,
  }) {
    final DateTime today = now ?? DateTime.now();
    final DateTime endOfToday = DateTime(today.year, today.month, today.day);
    final List<DateTime> candidates = _extractDateCandidates(text).where((dt) {
      if (dt.isAfter(endOfToday)) return false;
      if (dt.year < 2005) return false;
      if (birthDate != null && dt == birthDate) return false;
      if (expiryDate != null && dt == expiryDate) return false;
      return true;
    }).toList();
    if (candidates.isEmpty) return null;
    candidates.sort();
    return candidates.last;
  }

  static List<DateTime> _extractDateCandidates(String text) {
    final String normalized = normalizeDigits(text);
    final List<DateTime> candidates = [];
    final ymdRegex = RegExp(
        r'((?:19|20)\d{2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})');
    for (final m in ymdRegex.allMatches(normalized)) {
      final dt = calendarDate(
        int.tryParse(m.group(1)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(3)!),
      );
      if (dt != null) candidates.add(dt);
    }
    final dmyRegex = RegExp(
        r'(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*((?:19|20)\d{2})');
    for (final m in dmyRegex.allMatches(normalized)) {
      final dt = calendarDate(
        int.tryParse(m.group(3)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(1)!),
      );
      if (dt != null) candidates.add(dt);
    }
    final compactRegex = RegExp(r'(?<!\d)(20\d{2})(\d{2})(\d{2})(?!\d)');
    for (final m in compactRegex.allMatches(normalized)) {
      final dt = calendarDate(
        int.tryParse(m.group(1)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(3)!),
      );
      if (dt != null) candidates.add(dt);
    }
    return candidates;
  }

  /// Extracts Egyptian ID factory number (typically 2 letters + 7 digits, e.g. LO2579572)
  /// or general alphanumeric serial numbers.
  static List<String> extractSerialNumbers(String normalizedText) {
    final Set<String> serials = {};
    for (final m in RegExp(r'\b[A-Za-z]{1,4}[\-]?\d{4,12}\b')
        .allMatches(normalizedText)) {
      serials.add(m.group(0)!.toUpperCase());
    }
    return serials.toList();
  }

  static DateTime? calendarDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    try {
      final dt = DateTime(year, month, day);
      if (dt.year == year && dt.month == month && dt.day == day) return dt;
    } catch (_) {}
    return null;
  }
}
