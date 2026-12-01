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
      img.Image full = img.copyResize(
        decoded,
        width: decoded.width < 1600 ? 1600 : decoded.width,
      );
      full = img.grayscale(full);
      full = img.contrast(full, contrast: 125);
      final fullPath = '${tempDir.path}/id_full_$ts.png';
      await File(fullPath).writeAsBytes(img.encodePng(full));

      // Bottom-right crop for 14-digit National ID
      final cropX = (full.width * 0.25).round();
      final cropY = (full.height * 0.55).round();
      final cropW = full.width - cropX;
      final cropH = (full.height * 0.42).round().clamp(1, full.height - cropY);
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

    const digitWhitelist = '٠١٢٣٤٥٦٧٨٩0123456789/-';

    try {
      // 1. Try cropped bottom-right region with digits-only whitelist for National ID
      if (cropPath != null && File(cropPath).existsSync()) {
        for (final psm in ['6', '7', '11']) {
          if (nationalId != null || !File(cropPath).existsSync()) break;
          try {
            final text = await FlutterTesseractOcr.extractText(
              cropPath,
              language: 'ara',
              args: {
                'psm': psm,
                'tessedit_char_whitelist': digitWhitelist,
              },
            );
            debugPrint('OCR_CROP_RAW (psm $psm): $text');
            combinedRaw = '$combinedRaw\n$text';
            nationalId ??= extractNationalId(normalizeDigits(text));
          } catch (e) {
            debugPrint('Tesseract crop error: $e');
          }
        }
      }

      // 2. Full image pass with digits-only whitelist (handles both ID & expiry date)
      for (final psm in ['11', '6']) {
        if (nationalId != null && expiryDate != null) break;
        final pathForPass =
            File(fullPath).existsSync() ? fullPath : imageFile.path;
        try {
          final text = await FlutterTesseractOcr.extractText(
            pathForPass,
            language: 'ara',
            args: {
              'psm': psm,
              'tessedit_char_whitelist': digitWhitelist,
            },
          );
          debugPrint('OCR_FULL_RAW (psm $psm): $text');
          combinedRaw = '$combinedRaw\n$text';
          final normalized = normalizeDigits(text);
          nationalId ??= extractNationalId(normalized);
          expiryDate ??= extractExpiryDate(normalized);
        } catch (e) {
          debugPrint('Tesseract full error: $e');
        }
      }

      // 3. Fallback: Google ML Kit Latin
      if (nationalId == null || expiryDate == null) {
        final mlKitPath =
            File(fullPath).existsSync() ? fullPath : imageFile.path;
        final inputImage = InputImage.fromFilePath(mlKitPath);
        final textRecognizer =
            TextRecognizer(script: TextRecognitionScript.latin);
        try {
          final recognizedText = await textRecognizer.processImage(inputImage);
          debugPrint('OCR_MLKIT_RAW:\n${recognizedText.text}');
          combinedRaw = '$combinedRaw\n${recognizedText.text}';
          final normalized = normalizeDigits(recognizedText.text);
          nationalId ??= extractNationalId(normalized);
          expiryDate ??= extractExpiryDate(normalized);
        } catch (e) {
          debugPrint('ML Kit OCR error: $e');
        } finally {
          await textRecognizer.close();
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

  static String? extractNationalId(String text) {
    for (final line in text.split('\n')) {
      final digitsOnly = line.replaceAll(RegExp(r'[^\d]'), '');
      final egyptIdMatch = RegExp(r'[23]\d{13}').firstMatch(digitsOnly);
      if (egyptIdMatch != null) {
        return egyptIdMatch.group(0);
      }
    }
    final allDigits = text.replaceAll(RegExp(r'[^\d]'), '');
    final egyptGlobal = RegExp(r'[23]\d{13}').firstMatch(allDigits);
    if (egyptGlobal != null) return egyptGlobal.group(0);

    final fallbackMatch = RegExp(r'\d{14}').firstMatch(allDigits);
    return fallbackMatch?.group(0);
  }

  static DateTime? extractExpiryDate(String text) {
    final List<DateTime> candidates = [];

    final ymdRegex =
        RegExp(r'(20\d{2})\s*[/\-.\s]\s*(\d{1,2})\s*[/\-.\s]\s*(\d{1,2})');
    for (final m in ymdRegex.allMatches(text)) {
      final y = int.tryParse(m.group(1)!);
      final mo = int.tryParse(m.group(2)!);
      final d = int.tryParse(m.group(3)!);
      final dt = _validDate(y, mo, d);
      if (dt != null) candidates.add(dt);
    }

    final dmyRegex =
        RegExp(r'(\d{1,2})\s*[/\-.\s]\s*(\d{1,2})\s*[/\-.\s]\s*(20\d{2})');
    for (final m in dmyRegex.allMatches(text)) {
      final d = int.tryParse(m.group(1)!);
      final mo = int.tryParse(m.group(2)!);
      final y = int.tryParse(m.group(3)!);
      final dt = _validDate(y, mo, d);
      if (dt != null) candidates.add(dt);
    }

    if (candidates.isEmpty) return null;

    candidates.sort();
    return candidates.last;
  }

  static DateTime? _validDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    if (year < 2000 || year > 2099) return null;
    try {
      final dt = DateTime(year, month, day);
      if (dt.year == year && dt.month == month && dt.day == day) {
        return dt;
      }
    } catch (_) {}
    return null;
  }
}
