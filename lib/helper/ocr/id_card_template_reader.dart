import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:ride_sharing_user_app/helper/ocr/arabic_glyph_map.dart';
import 'package:ride_sharing_user_app/helper/ocr/card_image_preprocessor.dart';
import 'package:ride_sharing_user_app/helper/ocr/egyptian_id_field_extractor.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_engine.dart';

class TemplateFields {
  final String? firstName;
  final String? restName;
  final String? address;
  final String? nationalId;
  final String? gender;
  final DateTime? expiryDate;
  final String rawText;

  const TemplateFields({
    this.firstName,
    this.restName,
    this.address,
    this.nationalId,
    this.gender,
    this.expiryDate,
    this.rawText = '',
  });

  bool get hasUseful =>
      (firstName?.isNotEmpty ?? false) ||
      (restName?.isNotEmpty ?? false) ||
      (address?.isNotEmpty ?? false) ||
      nationalId != null ||
      gender != null ||
      expiryDate != null;
}

/// Reads the Egyptian national ID by the printed template, one field box
/// at a time, instead of guessing fields out of a single text blob.
///
/// Front, top to bottom on the right of the photo:
/// الإسم الاول، باقي الإسم، then two residence lines, then the 14 Arabic digits.
/// Back: النوع (ذكر / أنثى) and تاريخ الانتهاء next to «سارية حتى».
/// The birth date on the front is not the expiry.
class IdCardTemplateReader {
  static const Set<String> _headerWords = {
    'جمهورية',
    'العربية',
    'مصر',
    'بطاقة',
    'تحقيق',
    'الشخصية',
    'شخصيه',
  };

  static Future<TemplateFields> read(String cardPath) async {
    final bytes = await File(cardPath).readAsBytes();
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return const TemplateFields();
    final bool back = looksLikeBack(decoded);
    debugPrint('OCR template side=${back ? 'back' : 'front'}');
    final List<String> temps = [];
    try {
      if (back) {
        final String nidText = await _zone(
          decoded,
          temps,
          'back_nid',
          0.20,
          0.10,
          0.58,
          0.16,
          whitelist: ArabicGlyphMap.digitWhitelist,
        );
        final String genderText = await _zone(
          decoded,
          temps,
          'back_gender',
          0.50,
          0.32,
          0.28,
          0.16,
          whitelist: ArabicGlyphMap.letterWhitelist,
        );
        final String expiryText = await _zone(
          decoded,
          temps,
          'back_expiry',
          0.05,
          0.46,
          0.78,
          0.14,
          whitelist: ArabicGlyphMap.dateWhitelist,
        );
        return assembleBack(
          nationalIdText: nidText,
          genderText: genderText,
          expiryText: expiryText,
        );
      }
      final String firstText = await _zone(
        decoded,
        temps,
        'front_first',
        0.42,
        0.37,
        0.56,
        0.12,
        whitelist: ArabicGlyphMap.letterWhitelist,
      );
      final String restText = await _zone(
        decoded,
        temps,
        'front_rest',
        0.32,
        0.48,
        0.66,
        0.11,
        whitelist: ArabicGlyphMap.letterWhitelist,
      );
      final String address1 = await _zone(
        decoded,
        temps,
        'front_addr1',
        0.32,
        0.58,
        0.66,
        0.10,
        whitelist: ArabicGlyphMap.letterWhitelist,
      );
      final String address2 = await _zone(
        decoded,
        temps,
        'front_addr2',
        0.32,
        0.67,
        0.66,
        0.10,
        whitelist: ArabicGlyphMap.letterWhitelist,
      );
      final String nidText = await _zone(
        decoded,
        temps,
        'front_nid',
        0.18,
        0.77,
        0.78,
        0.12,
        whitelist: ArabicGlyphMap.digitWhitelist,
      );
      return assembleFront(
        firstNameText: firstText,
        restNameText: restText,
        addressLine1: address1,
        addressLine2: address2,
        nationalIdText: nidText,
      );
    } finally {
      for (final String path in temps) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
    }
  }

  /// The back of the card carries a black barcode under the expiry line.
  static bool looksLikeBack(img.Image card) {
    final int w = card.width;
    final int h = card.height;
    if (w < 40 || h < 40) return false;
    final int y0 = (h * 0.72).round();
    int dark = 0;
    int total = 0;
    for (int y = y0; y < h; y += 2) {
      for (int x = 0; x < w; x += 2) {
        final pixel = card.getPixel(x, y);
        final double lum =
            (pixel.r.toDouble() + pixel.g.toDouble() + pixel.b.toDouble()) / 3;
        total++;
        if (lum < 90) dark++;
      }
    }
    if (total == 0) return false;
    return dark / total > 0.22;
  }

  static TemplateFields assembleFront({
    String firstNameText = '',
    String restNameText = '',
    String addressLine1 = '',
    String addressLine2 = '',
    String nationalIdText = '',
    DateTime? now,
  }) {
    final String? firstName = fieldLine(firstNameText);
    final String? restName = fieldLine(restNameText);
    final String? line1 = fieldLine(addressLine1);
    final String? line2 = fieldLine(addressLine2);
    final String address = [line1, line2]
        .whereType<String>()
        .where((line) => line.isNotEmpty)
        .join(' ');
    final String? nationalId = nationalIdFromGlyphs(nationalIdText, now: now);
    return TemplateFields(
      firstName: firstName,
      restName: restName,
      address: address.isEmpty ? null : address,
      nationalId: nationalId,
      gender: nationalId == null
          ? null
          : EgyptianIdFieldExtractor.genderFromNationalId(nationalId),
      rawText: [firstNameText, restNameText, addressLine1, addressLine2, nationalIdText]
          .join('\n'),
    );
  }

  static TemplateFields assembleBack({
    String nationalIdText = '',
    String genderText = '',
    String expiryText = '',
    DateTime? now,
  }) {
    final String? nationalId = nationalIdFromGlyphs(nationalIdText, now: now);
    return TemplateFields(
      nationalId: nationalId,
      gender: genderFromZone(genderText) ??
          (nationalId == null
              ? null
              : EgyptianIdFieldExtractor.genderFromNationalId(nationalId)),
      expiryDate: expiryFromZone(expiryText, now: now),
      rawText: [nationalIdText, genderText, expiryText].join('\n'),
    );
  }

  /// The strongest Arabic line in a field box. Header labels are dropped,
  /// and a clipped sliver of the line below loses to the real line.
  static String? fieldLine(String raw) {
    String? best;
    var bestLetters = 0;
    for (final String rawLine in raw.split(RegExp(r'[\r\n]+'))) {
      final String cleaned = ArabicGlyphMap.arabicLine(rawLine);
      if (cleaned.isEmpty) continue;
      final List<String> words = cleaned
          .split(' ')
          .where((word) => word.isNotEmpty && word != '-')
          .toList();
      if (words.isEmpty || words.every(_headerWords.contains)) continue;
      final int letters = words.fold<int>(0, (sum, word) => sum + word.length);
      if (letters > bestLetters) {
        bestLetters = letters;
        best = words.join(' ');
      }
    }
    if (bestLetters < 2) return null;
    return best;
  }

  /// A 14-digit national ID written with Arabic-Indic or Western digits.
  /// A longer glued run is not sliced. A birth date on the same crop stays
  /// a separate short run because it contains slashes.
  static String? nationalIdFromGlyphs(String raw, {DateTime? now}) {
    final List<String> matches = [];
    for (final String line in raw.split(RegExp(r'[\r\n]+'))) {
      final StringBuffer joined = StringBuffer();
      for (final String token in line.split(RegExp(r'\s+'))) {
        if (token.contains('/') || token.contains('\\') || token.contains('-')) {
          continue;
        }
        joined.write(ArabicGlyphMap.collectWesternDigits(token));
      }
      final String digits = joined.toString();
      if (digits.length == 14 &&
          EgyptianIdFieldExtractor.isPlausibleEgyptianNationalId(
            digits,
            now: now,
          )) {
        matches.add(digits);
      }
    }
    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final int ga = EgyptianIdFieldExtractor.governorateCodes.contains(a.substring(7, 9))
          ? 1
          : 0;
      final int gb = EgyptianIdFieldExtractor.governorateCodes.contains(b.substring(7, 9))
          ? 1
          : 0;
      return gb.compareTo(ga);
    });
    return matches.first;
  }

  static String? genderFromZone(String raw) {
    final String compact = raw.replaceAll(RegExp(r'\s+'), '');
    if (compact.contains('أنثى') ||
        compact.contains('انثى') ||
        compact.contains('أنثي') ||
        compact.contains('انثي')) {
      return 'female';
    }
    if (compact.contains('ذكر')) return 'male';
    return null;
  }

  /// Expiry is the date on the «سارية حتى» line. A past birth date is ignored.
  static DateTime? expiryFromZone(String raw, {DateTime? now}) {
    final String normalized = ArabicGlyphMap.normalizeDigits(raw);
    for (final String line in normalized.split(RegExp(r'[\r\n]+'))) {
      if (!line.contains('حتى') && !line.contains('سارية') && !line.contains('ساريه')) {
        continue;
      }
      final DateTime? onLine =
          EgyptianIdFieldExtractor.extractExpiryDate(line, now: now);
      if (onLine != null) return onLine;
    }
    return EgyptianIdFieldExtractor.extractExpiryDate(normalized, now: now);
  }

  static Future<String> _zone(
    img.Image card,
    List<String> temps,
    String tag,
    double fx,
    double fy,
    double fw,
    double fh, {
    required String whitelist,
  }) async {
    final int x = (card.width * fx).round().clamp(0, card.width - 1);
    final int y = (card.height * fy).round().clamp(0, card.height - 1);
    final int w = (card.width * fw).round().clamp(1, card.width - x);
    final int h = (card.height * fh).round().clamp(1, card.height - y);
    img.Image crop = img.copyCrop(card, x: x, y: y, width: w, height: h);
    if (crop.width < 900) {
      crop = img.copyResize(
        crop,
        width: 1200,
        interpolation: img.Interpolation.cubic,
      );
    }
    crop = CardImagePreprocessor.applyClahe(img.grayscale(crop));
    final Directory dir = await getTemporaryDirectory();
    final String path =
        '${dir.path}/id_${tag}_${DateTime.now().microsecondsSinceEpoch}.png';
    await File(path).writeAsBytes(img.encodePng(crop));
    temps.add(path);
    final TesseractOcrEngine engine = TesseractOcrEngine();
    final first = await engine.recognize(
      path,
      psm: '7',
      language: 'ara',
      whitelist: whitelist,
    );
    if (first.text.trim().isNotEmpty) return first.text;
    final second = await engine.recognize(path, psm: '7', language: 'ara');
    return second.text;
  }
}
