import 'package:ride_sharing_user_app/helper/ocr/egyptian_id_field_extractor.dart';

class ArabicNameAddressResult {
  final String? name;
  final String? firstName;
  final String? restName;
  final String? address;

  const ArabicNameAddressResult({
    this.name,
    this.firstName,
    this.restName,
    this.address,
  });
}

/// Dedicated Arabic post-processing, parsing, and multi-variant fusion
/// for the Egyptian National ID front-side Full Name and Address.
class ArabicNameAddressExtractor {
  static const Set<String> _localityWords = {
    'مركز',
    'قسم',
    'محافظة',
    'مدينة',
    'حي',
    'حى',
  };

  static const Set<String> _streetWords = {
    'شارع',
    'حارة',
    'كفر',
    'نجع',
    'عزبة',
    'دوار',
    'حوض',
    'ناحية',
    'بندر',
    'طريق',
    'متفرع',
    'قرية',
  };

  static const Set<String> _addressWords = {
    'شارع',
    'حارة',
    'متفرع',
    'حي',
    'حى',
    'مدينة',
    'مركز',
    'قسم',
    'محافظة',
    'برج',
    'عمارة',
    'دور',
    'شقة',
    'عقار',
    'بلوك',
    'منطقة',
    'نجع',
    'عزبة',
    'كفر',
    'دوار',
    'حوض',
    'ناحية',
    'بندر',
    'كوبري',
    'طريق',
    'ميدان',
    'قرية',
    'عنوان',
    'العنوان',
    'شياخة',
    'مساكن',
  };

  static const Set<String> _shortNameWords = {
    'بن',
    'ابو',
    'أبو',
    'طه',
    'مي',
    'مى',
    'آل',
    'أم',
    'ام',
  };

  static const Set<String> _headerWords = {
    'جمهورية',
    'العربية',
    'بطاقة',
    'تحقيق',
    'الشخصية',
    'شخصيه',
    'الرقم',
    'القومي',
    'قومي',
    'الديانة',
    'تاريخ',
    'الميلاد',
    'سارية',
    'حتى',
    'مولود',
    'الجنسية',
    'الوظيفة',
    'الشرطة',
    'الاسم',
    'الإسم',
    'الاول',
    'الأول',
    'باقي',
    'محل',
    'الإقامة',
    'الاقامة',
    'الصورة',
    'الإصدار',
    'الاصدار',
    'الانتهاء',
    'المهنة',
    'الاجتماعية',
    'المصنع',
    'النوع',
  };

  static const Set<String> _religionOrGenderWords = {
    'ذكر',
    'أنثى',
    'انثى',
    'أنثي',
    'انثي',
    'مسلم',
    'مسلمة',
    'مسيحي',
    'مسيحية',
  };

  /// Preserves Arabic letters (including dots/hamza), Arabic-Indic/ASCII digits
  /// for addresses, and cleans OCR punctuation noise without merging words.
  static String cleanArabicLine(String raw, {bool keepDigits = true}) {
    String s = raw
        // Remove tatweel/kashida & diacritics that aren't dots
        .replaceAll('\u0640', '')
        .replaceAll(RegExp(r'[\u064B-\u0652]'), '');
    if (keepDigits) {
      s = s.replaceAll(RegExp(r'[^\u0621-\u064A\u0660-\u06690-9\s\-/]'), ' ');
    } else {
      s = s.replaceAll(RegExp(r'[^\u0621-\u064A\s]'), ' ');
    }
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Strips known card label tokens from the start/end of a line instead of
  /// discarding the entire line if a label bled into the same OCR line.
  static String _stripCardLabels(String line) {
    final tokens = line.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return '';
    // If majority of tokens are header words, treat whole line as header.
    final int headerHits = tokens.where(_headerWords.contains).length;
    if (headerHits >= 2 || (tokens.length == 1 && headerHits == 1)) {
      return '';
    }
    final filtered =
        tokens.where((t) => !_headerWords.contains(t)).toList();
    return filtered.join(' ');
  }

  static ArabicNameAddressResult parseNameAndAddress(String text) {
    final List<_ParsedLine> lines = [];
    for (final String raw in text.split(RegExp(r'[\r\n]+'))) {
      final _ParsedLine? line = _classifyLine(raw);
      if (line != null) lines.add(line);
    }

    int? addressStart = _addressStart(lines);

    // Fallback when address has no fixed keyword:
    // Only split after we have already seen at least one name line (or 2+ name lines),
    // and the following line looks like an address (has street/building digits or is the 3rd+ non-header line).
    if (addressStart == null) {
      int seenNameLines = 0;
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].header || lines[i].number || lines[i].religionOrGender) {
          continue;
        }
        if (seenNameLines >= 1 && lines[i].hasSmallDigits) {
          addressStart = i;
          break;
        }
        if (seenNameLines >= 2) {
          addressStart = i;
          break;
        }
        if (lines[i].isName) {
          seenNameLines++;
        }
      }
    }

    final List<_ParsedLine> nameLines = [];
    if (addressStart != null) {
      for (int i = 0; i < addressStart; i++) {
        if (lines[i].isName) nameLines.add(lines[i]);
      }
    } else {
      for (int i = 0; i < lines.length; i++) {
        if (!lines[i].isName) continue;
        nameLines.add(lines[i]);
        while (nameLines.length < 4 &&
            i + 1 < lines.length &&
            lines[i + 1].isName) {
          i++;
          nameLines.add(lines[i]);
        }
        break;
      }
    }

    String? firstName;
    String? restName;
    if (nameLines.length == 1) {
      final List<String> words = nameLines.first.nameWords;
      final int take = _firstNameWordCount(words);
      firstName = words.take(take).join(' ');
      if (words.length > take) {
        restName = words.skip(take).join(' ');
      }
    } else if (nameLines.isNotEmpty) {
      firstName = nameLines.first.nameWords.join(' ');
      final String rest =
          nameLines.skip(1).expand((line) => line.nameWords).join(' ');
      restName = rest.isEmpty ? null : rest;
    }

    final String name = [firstName, restName]
        .whereType<String>()
        .where((part) => part.trim().isNotEmpty)
        .join(' ');

    final List<String> addressParts = [];
    if (addressStart != null) {
      for (int i = addressStart;
          i < lines.length && addressParts.length < 2;
          i++) {
        final _ParsedLine line = lines[i];
        if (line.header || line.number || line.religionOrGender) continue;
        addressParts.add(line.addressText);
      }
    } else {
      for (final _ParsedLine line in lines) {
        if (line.address && addressParts.length < 2) {
          addressParts.add(line.addressText);
        }
      }
    }

    final String joinedAddress = addressParts.join(' ').trim();
    final bool validAddress =
        RegExp(r'[\u0621-\u064Aa-zA-Z]').allMatches(joinedAddress).length >= 3;

    return ArabicNameAddressResult(
      name: name.isEmpty ? null : name,
      firstName: firstName,
      restName: restName,
      address: validAddress ? joinedAddress : null,
    );
  }

  /// Parses an isolated Address-region OCR text without requiring a preceding Name.
  static String? parseAddressRegion(String text) {
    final List<String> parts = [];
    for (final raw in text.split(RegExp(r'[\r\n]+'))) {
      final parsed = _classifyLine(raw);
      if (parsed == null ||
          parsed.header ||
          parsed.number ||
          parsed.religionOrGender) {
        continue;
      }
      if (parsed.address || parsed.hasSmallDigits || parsed.words.length >= 2) {
        parts.add(parsed.addressText);
        if (parts.length >= 2) break;
      }
    }
    return parts.isEmpty ? null : parts.join(' ');
  }

  /// Fuses multiple OCR readings from different preprocessing variants and
  /// region crops using quality + cross-variant agreement scoring.
  static ArabicNameAddressResult fuseReadings({
    required List<String> fullReadings,
    List<String> nameRegionReadings = const [],
    List<String> addressRegionReadings = const [],
  }) {
    final List<ArabicNameAddressResult> nameCandidates = [];
    final List<String> addrCandidates = [];

    for (final r in [...nameRegionReadings, ...fullReadings]) {
      final parsed = parseNameAndAddress(r);
      if (parsed.name != null) nameCandidates.add(parsed);
    }

    for (final r in addressRegionReadings) {
      final addr = parseAddressRegion(r);
      if (addr != null) addrCandidates.add(addr);
    }
    for (final r in fullReadings) {
      final parsed = parseNameAndAddress(r);
      if (parsed.address != null) addrCandidates.add(parsed.address!);
    }

    final ArabicNameAddressResult bestName = _selectBestName(nameCandidates);
    final String? bestAddress = _selectBestAddress(addrCandidates);

    return ArabicNameAddressResult(
      name: bestName.name,
      firstName: bestName.firstName,
      restName: bestName.restName,
      address: bestAddress,
    );
  }

  static ArabicNameAddressResult _selectBestName(
      List<ArabicNameAddressResult> candidates) {
    if (candidates.isEmpty) return const ArabicNameAddressResult();
    double score(ArabicNameAddressResult c) {
      final words = (c.name ?? '').split(' ').where((w) => w.isNotEmpty).toList();
      double s = 0;
      if (c.firstName != null) s += 20;
      if (c.restName != null) s += 25;
      if (words.length >= 3 && words.length <= 5) s += 25;
      // Reward clean Arabic words >= 3 chars, penalize 1-char fragments
      for (final w in words) {
        s += w.length >= 3 ? 6 : (_shortNameWords.contains(w) ? 4 : -8);
      }
      // Cross-variant agreement bonus
      final tokens = words.toSet();
      for (final other in candidates) {
        if (identical(other, c)) continue;
        final otherTokens = (other.name ?? '').split(' ').toSet();
        s += tokens.intersection(otherTokens).length * 5;
      }
      return s;
    }

    return candidates.reduce((a, b) => score(a) >= score(b) ? a : b);
  }

  static String? _selectBestAddress(List<String> candidates) {
    if (candidates.isEmpty) return null;
    double score(String addr) {
      final words = addr.split(' ').where((w) => w.isNotEmpty).toList();
      double s = 0;
      if (words.any(_localityWords.contains)) s += 25;
      if (words.any(_addressWords.contains)) s += 20;
      if (RegExp(r'[0-9٠-٩]').hasMatch(addr)) s += 10;
      for (final w in words) {
        if (RegExp(r'^[0-9٠-٩]+$').hasMatch(w)) {
          s += 5;
        } else if (w.length >= 2) {
          s += 4;
        } else {
          s -= 6;
        }
      }
      // Cross-variant token agreement bonus
      final tokens = words.toSet();
      for (final other in candidates) {
        if (identical(other, addr)) continue;
        final otherTokens = other.split(' ').toSet();
        s += tokens.intersection(otherTokens).length * 4;
      }
      return s;
    }

    return candidates.reduce((a, b) => score(a) >= score(b) ? a : b);
  }

  static int? _addressStart(List<_ParsedLine> lines) {
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].header || !_isLocality(lines[i])) continue;
      if (i > 0 && !_isStreet(lines[i])) {
        final _ParsedLine previous = lines[i - 1];
        if (!previous.header &&
            !previous.number &&
            !previous.religionOrGender) {
          return i - 1;
        }
      }
      return i;
    }
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].address && !lines[i].header) return i;
    }
    return null;
  }

  static bool _isLocality(_ParsedLine line) =>
      line.words.any(_localityWords.contains);

  static bool _isStreet(_ParsedLine line) {
    if (line.words.any(_streetWords.contains)) return true;
    if (line.words.isEmpty) return false;
    final String first = line.words.first;
    return first == 'ش' ||
        first == 'شر' ||
        first == 'شن' ||
        first.startsWith('شار');
  }

  static int _firstNameWordCount(List<String> words) {
    if (words.length >= 2 &&
        (words.first == 'عبد' || words.first == 'أبو' || words.first == 'ابو')) {
      return 2;
    }
    return 1;
  }

  static _ParsedLine? _classifyLine(String raw) {
    final String normalizedRaw = EgyptianIdFieldExtractor.normalizeDigits(raw);
    final int digitCount = RegExp(r'\d').allMatches(normalizedRaw).length;
    final String cleanedWithDigits = cleanArabicLine(raw, keepDigits: true);
    if (cleanedWithDigits.isEmpty) return null;

    final String stripped = _stripCardLabels(cleanedWithDigits);
    if (stripped.isEmpty) {
      return const _ParsedLine(
        words: [],
        nameWords: [],
        addressText: '',
        isName: false,
        address: false,
        header: true,
        religionOrGender: false,
        number: false,
        hasSmallDigits: false,
      );
    }

    final List<String> allTokens = stripped.split(' ').where((word) {
      if (RegExp(r'^[0-9٠-٩]+$').hasMatch(word)) return true;
      if (word.length >= 2) return true;
      return word == 'ش';
    }).toList();
    if (allTokens.isEmpty) return null;

    final List<String> nameWords = allTokens.where((word) {
      if (RegExp(r'^[0-9٠-٩\-/]+$').hasMatch(word)) return false;
      if (word.length >= 3) return true;
      return _shortNameWords.contains(word);
    }).toList();

    final bool religionOrGender = allTokens.any(_religionOrGenderWords.contains);
    final bool address = allTokens.any(_addressWords.contains) ||
        RegExp(r'(^|\s)ش(\s|$)').hasMatch(stripped);
    final bool number = digitCount >= 8;
    final bool hasSmallDigits = digitCount >= 1 && digitCount <= 5;
    final bool isName = !religionOrGender &&
        !address &&
        !number &&
        !hasSmallDigits &&
        nameWords.isNotEmpty &&
        nameWords.length <= 4;

    return _ParsedLine(
      words: allTokens,
      nameWords: nameWords,
      addressText: allTokens.join(' '),
      isName: isName,
      address: address,
      header: false,
      religionOrGender: religionOrGender,
      number: number,
      hasSmallDigits: hasSmallDigits,
    );
  }
}

class _ParsedLine {
  final List<String> words;
  final List<String> nameWords;
  final String addressText;
  final bool isName;
  final bool address;
  final bool header;
  final bool religionOrGender;
  final bool number;
  final bool hasSmallDigits;

  const _ParsedLine({
    required this.words,
    required this.nameWords,
    required this.addressText,
    required this.isName,
    required this.address,
    required this.header,
    required this.religionOrGender,
    required this.number,
    required this.hasSmallDigits,
  });
}
