import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class IdCardOcrResult {
  final String? nationalId;
  final DateTime? expiryDate;
  final String rawText;

  const IdCardOcrResult({
    this.nationalId,
    this.expiryDate,
    this.rawText = '',
  });

  bool get hasData => nationalId != null || expiryDate != null;
}

class IdCardOcrHelper {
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

  /// Prepares an upscaled grayscale full image and a cropped bottom-right
  /// region (where the 14-digit National ID is printed on Egyptian IDs).
  static Future<({String? fullPath, String? idCropPath})> _preprocessImage(
      String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return (fullPath: null, idCropPath: null);

      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;

      // Full image: upscale + grayscale + mild contrast
      final int targetWidth = decoded.width > 1600
          ? 1600
          : (decoded.width < 1200 ? 1400 : decoded.width);
      img.Image full = img.copyResize(decoded, width: targetWidth);
      full = img.grayscale(full);
      full = img.contrast(full, contrast: 125);
      final fullPath = '${tempDir.path}/id_full_$ts.png';
      await File(fullPath).writeAsBytes(img.encodePng(full));

      // Bottom band: the 14-digit National ID is printed along the bottom
      // of an Egyptian ID, not only in the bottom-right corner.
      final cropX = 0;
      final cropY = (full.height * 0.58).round();
      final cropW = full.width;
      final int cropH = (full.height - cropY).clamp(1, full.height).toInt();
      img.Image crop = img.copyCrop(
        full,
        x: cropX,
        y: cropY,
        width: cropW,
        height: cropH,
      );
      crop = img.contrast(crop, contrast: 140);
      final idCropPath = '${tempDir.path}/id_crop_$ts.png';
      await File(idCropPath).writeAsBytes(img.encodePng(crop));

      return (fullPath: fullPath, idCropPath: idCropPath);
    } catch (e) {
      debugPrint('OCR preprocess error: $e');
      return (fullPath: null, idCropPath: null);
    }
  }

  static Future<IdCardOcrResult> extractFromImage(XFile imageFile) async {
    String? nationalId;
    DateTime? expiryDate;
    String combinedRaw = '';

    final prep = await _preprocessImage(imageFile.path);
    final fullPath = prep.fullPath ?? imageFile.path;
    final cropPath = prep.idCropPath;

    try {
      final String fullText = await _readText(fullPath);
      combinedRaw = fullText;
      final String normalizedFull = normalizeDigits(fullText);
      nationalId = extractNationalId(normalizedFull);
      expiryDate = extractExpiryDate(normalizedFull);

      if ((nationalId == null || expiryDate == null) &&
          cropPath != null &&
          File(cropPath).existsSync()) {
        final String cropText = await _readText(
          cropPath,
          digitsOnly: true,
          psm: '7',
        );
        combinedRaw = '$combinedRaw\n$cropText';
        final String normalizedCrop = normalizeDigits(cropText);
        nationalId ??= extractNationalId(normalizedCrop);
        expiryDate ??= extractExpiryDate(normalizedCrop);
      }

      if (nationalId == null || expiryDate == null) {
        final String mlText = await _readWithMlKit(fullPath);
        if (mlText.isNotEmpty) {
          combinedRaw = '$combinedRaw\n$mlText';
          final String normalizedMl = normalizeDigits(mlText);
          nationalId ??= extractNationalId(normalizedMl);
          expiryDate ??= extractExpiryDate(normalizedMl);
        }
      }
    } finally {
      for (final p in [prep.fullPath, prep.idCropPath]) {
        if (p != null) {
          try {
            await File(p).delete();
          } catch (_) {}
        }
      }
    }

    debugPrint(
        'OCR_RESULT => nationalId: $nationalId, expiryDate: $expiryDate');
    return IdCardOcrResult(
      nationalId: nationalId,
      expiryDate: expiryDate,
      rawText: combinedRaw,
    );
  }

  static Future<String> _readText(
    String path, {
    bool digitsOnly = false,
    String psm = '6',
  }) async {
    if (!File(path).existsSync()) return '';
    try {
      final Map<String, String> args = {'psm': psm};
      if (digitsOnly) {
        args['tessedit_char_whitelist'] = '0123456789/-';
      }
      final text = await FlutterTesseractOcr.extractText(
        path,
        language: 'ara',
        args: args,
      );
      debugPrint('OCR_RAW (psm $psm digits=$digitsOnly): $text');
      return text;
    } catch (e) {
      debugPrint('Tesseract error: $e');
      return '';
    }
  }

  static Future<String> _readWithMlKit(String path) async {
    if (!File(path).existsSync()) return '';
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognizedText = await textRecognizer
          .processImage(InputImage.fromFilePath(path));
      debugPrint('OCR_MLKIT_RAW:\n${recognizedText.text}');
      return recognizedText.text;
    } catch (e) {
      debugPrint('ML Kit OCR error: $e');
      return '';
    } finally {
      await textRecognizer.close();
    }
  }

  static const Set<String> _governorateCodes = {
    '01', '02', '03', '04',
    '11', '12', '13', '14', '15', '16', '17', '18', '19',
    '21', '22', '23', '24', '25', '26', '27', '28', '29',
    '31', '32', '33', '34', '35',
    '88',
  };

  /// Egyptian national ID: century + YYMMDD + governorate + sequence.
  /// A 14-digit run that fails the birth date is rejected so OCR noise
  /// is not saved as the driver's ID.
  static bool isPlausibleEgyptianNationalId(String id, {DateTime? now}) {
    if (!RegExp(r'^[23]\d{13}$').hasMatch(id)) return false;
    final int century = id[0] == '2' ? 1900 : 2000;
    final int year = century + int.parse(id.substring(1, 3));
    final int month = int.parse(id.substring(3, 5));
    final int day = int.parse(id.substring(5, 7));
    final DateTime? birth = _calendarDate(year, month, day);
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

  static String? extractNationalId(String text, {DateTime? now}) {
    final String normalized = normalizeDigits(text);
    final Map<String, int> scores = {};

    void consider(String candidate, int score) {
      if (!isPlausibleEgyptianNationalId(candidate, now: now)) return;
      var weighted = score;
      if (_governorateCodes.contains(candidate.substring(7, 9))) {
        weighted += 30;
      }
      final int previous = scores[candidate] ?? 0;
      if (weighted > previous) scores[candidate] = weighted;
    }

    for (final match
        in RegExp(r'(?<!\d)[23]\d{13}(?!\d)').allMatches(normalized)) {
      consider(match.group(0)!, 100);
    }

    for (final line in normalized.split(RegExp(r'[\r\n]+'))) {
      final String compact = line.replaceAll(RegExp(r'[^\d]'), '');
      if (compact.length == 14) {
        consider(compact, 90);
      } else if (compact.length > 14 && compact.length <= 18) {
        for (int i = 0; i <= compact.length - 14; i++) {
          consider(compact.substring(i, i + 14), 40);
        }
      }
    }

    for (final match in RegExp(r'\d{14,18}').allMatches(normalized)) {
      final String run = match.group(0)!;
      if (run.length == 14) {
        consider(run, 80);
      } else {
        for (int i = 0; i <= run.length - 14; i++) {
          consider(run.substring(i, i + 14), 25);
        }
      }
    }

    if (scores.isEmpty) return null;
    return scores.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static DateTime? extractExpiryDate(String text, {DateTime? now}) {
    final List<DateTime> candidates = [];
    final DateTime today = now ?? DateTime.now();

    final ymdRegex =
        RegExp(r'(20\d{2})\s*[/\-.\s]\s*(\d{1,2})\s*[/\-.\s]\s*(\d{1,2})');
    for (final m in ymdRegex.allMatches(text)) {
      final dt = _validDate(
        int.tryParse(m.group(1)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(3)!),
      );
      if (dt != null) candidates.add(dt);
    }

    final dmyRegex =
        RegExp(r'(\d{1,2})\s*[/\-.\s]\s*(\d{1,2})\s*[/\-.\s]\s*(20\d{2})');
    for (final m in dmyRegex.allMatches(text)) {
      final dt = _validDate(
        int.tryParse(m.group(3)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(1)!),
      );
      if (dt != null) candidates.add(dt);
    }

    final compactRegex = RegExp(r'(?<!\d)(20\d{2})(\d{2})(\d{2})(?!\d)');
    for (final m in compactRegex.allMatches(text)) {
      final dt = _validDate(
        int.tryParse(m.group(1)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(3)!),
      );
      if (dt != null) candidates.add(dt);
    }

    if (candidates.isEmpty) return null;

    final DateTime startOfToday = DateTime(today.year, today.month, today.day);
    final List<DateTime> future =
        candidates.where((date) => !date.isBefore(startOfToday)).toList();
    final List<DateTime> pool = future.isNotEmpty ? future : candidates;
    pool.sort();
    return pool.last;
  }

  static DateTime? _calendarDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    try {
      final dt = DateTime(year, month, day);
      if (dt.year == year && dt.month == month && dt.day == day) return dt;
    } catch (_) {}
    return null;
  }

  static DateTime? _validDate(int? year, int? month, int? day) {
    if (year == null || year < 2000 || year > 2099) return null;
    return _calendarDate(year, month, day);
  }
}
