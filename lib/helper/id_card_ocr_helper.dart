import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ride_sharing_user_app/helper/ocr/arabic_name_address_extractor.dart';
import 'package:ride_sharing_user_app/helper/ocr/card_image_preprocessor.dart';
import 'package:ride_sharing_user_app/helper/ocr/egyptian_id_field_extractor.dart';
import 'package:ride_sharing_user_app/helper/ocr/id_card_template_reader.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_engine.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_result_fusion.dart';
import 'package:ride_sharing_user_app/util/app_constants.dart';

class IdCardOcrResult {
  final String? nationalId;
  final DateTime? birthDate;
  final DateTime? issueDate;
  final DateTime? expiryDate;
  final String? fullName;
  final String? firstName;
  final String? restName;
  final String? address;
  final String? gender;
  final String? factoryNumber;
  final List<String> allIds;
  final List<String> phoneNumbers;
  final List<String> dates;
  final List<String> serialNumbers;
  final List<String> otherLines;
  final Map<String, double> fieldConfidences;
  final String rawText;

  const IdCardOcrResult({
    this.nationalId,
    this.birthDate,
    this.issueDate,
    this.expiryDate,
    this.fullName,
    this.firstName,
    this.restName,
    this.address,
    this.gender,
    this.factoryNumber,
    this.allIds = const [],
    this.phoneNumbers = const [],
    this.dates = const [],
    this.serialNumbers = const [],
    this.otherLines = const [],
    this.fieldConfidences = const {},
    this.rawText = '',
  });

  bool get hasData =>
      nationalId != null ||
      birthDate != null ||
      issueDate != null ||
      expiryDate != null ||
      (fullName?.isNotEmpty ?? false) ||
      (address?.isNotEmpty ?? false) ||
      (factoryNumber?.isNotEmpty ?? false) ||
      allIds.isNotEmpty ||
      phoneNumbers.isNotEmpty ||
      dates.isNotEmpty ||
      serialNumbers.isNotEmpty ||
      otherLines.isNotEmpty;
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

  static String? genderFromText(String text) {
    final List<String> lines = text.split(RegExp(r'[\r\n]+'));
    for (int i = 0; i < lines.length; i++) {
      if (!lines[i].contains('نوع')) continue;
      final String window = i + 1 < lines.length
          ? '${lines[i]} ${lines[i + 1]}'
          : lines[i];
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

  /// Digit 13 of an Egyptian national ID is odd for male and even for female.
  static String? genderFromNationalId(String id) {
    final digits = normalizeDigits(id).replaceAll(RegExp(r'\D'), '');
    if (digits.length < 13) return null;
    final marker = int.tryParse(digits[12]);
    if (marker == null) return null;
    return marker.isOdd ? 'male' : 'female';
  }

  static int _arabicScore(String text) {
    var score = 0;
    for (final int rune in text.runes) {
      if (rune >= 0x0621 && rune <= 0x064A) score += 3;
      if (rune >= 0x0660 && rune <= 0x0669) score += 2;
    }
    return score;
  }

  static int _orientationScore(String text) {
    var score = _arabicScore(text);
    final String normalized = normalizeDigits(text);
    if (exactNationalIds(normalized).isNotEmpty) score += 120;
    final parsed = parseNameAndAddress(text);
    if (parsed.name != null) score += 60;
    if (parsed.address != null) score += 60;
    if (extractExpiryDate(normalized) != null) score += 40;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (_headerWords.contains(word) ||
          _localityWords.contains(word) ||
          _addressWords.contains(word)) {
        score += 35;
      }
    }
    return score;
  }

  /// Enhances dark printed text/digits against uneven lighting and watermarks
  /// using glare suppression + tile-based CLAHE.
  static img.Image _enhanceForOcr(img.Image src, {int contrast = 150}) {
    final img.Image glareFree = CardImagePreprocessor.suppressGlare(src);
    return CardImagePreprocessor.applyClahe(glareFree);
  }

  /// Camera photos are stored sideways. Tesseract ignores EXIF, so the card
  /// has to be rotated until the Arabic letters are actually readable.
  static Future<({String path, String firstText, List<String> temps})>
      _uprightCard(String source) async {
    final List<String> temps = [];
    try {
      final bytes = await File(source).readAsBytes();
      final scaled = CardImagePreprocessor.decodeAndScale(bytes);
      if (scaled == null) {
        return (path: source, firstText: '', temps: temps);
      }
      final img.Image image = CardImagePreprocessor.detectCardRegion(scaled);

      final dir = await getTemporaryDirectory();
      final int ts = DateTime.now().millisecondsSinceEpoch;

      Future<String> write(img.Image picture, String name) async {
        final String out = '${dir.path}/$name.png';
        await File(out).writeAsBytes(img.encodePng(picture));
        temps.add(out);
        return out;
      }

      final String uprightPath = await write(image, 'id_upright_$ts');
      final img.Image enhanced = _enhanceForOcr(image, contrast: 145);
      final String enhancedPath = await write(enhanced, 'id_enh_$ts');
      final String uprightText = await _readText(enhancedPath, psm: '6');
      String bestPath = uprightPath;
      String bestText = uprightText;
      int bestScore = _orientationScore(uprightText);
      debugPrint('OCR angle 0 orientationScore=$bestScore');

      final parsed0 = parseNameAndAddress(uprightText);
      final bool alreadyReadable = exactNationalIds(uprightText).isNotEmpty ||
          (parsed0.name != null && parsed0.address != null);

      if (!alreadyReadable) {
        for (final int angle in [90, 180, 270]) {
          final img.Image rotated = img.copyRotate(image, angle: angle);
          final String path = await write(rotated, 'id_rot_${ts}_$angle');
          final img.Image rotEnh = _enhanceForOcr(rotated, contrast: 145);
          final String rotEnhPath = await write(rotEnh, 'id_rotenh_${ts}_$angle');
          final String text = await _readText(rotEnhPath, psm: '6');
          final int score = _orientationScore(text);
          debugPrint('OCR angle $angle orientationScore=$score');
          if (score > bestScore) {
            bestScore = score;
            bestPath = path;
            bestText = text;
          }
        }
      }
      debugPrint('OCR chosen orientationScore=$bestScore');
      return (path: bestPath, firstText: bestText, temps: temps);
    } catch (e) {
      debugPrint('OCR upright error: $e');
      return (path: source, firstText: '', temps: temps);
    }
  }

  static Future<IdCardOcrResult> extractFromImage(
    XFile imageFile, {
    OcrEngineConfig config = const OcrEngineConfig(),
  }) async {
    // Gemini reads Egyptian ID cards directly (structured fields + raw text),
    // so try it first; Cloud Vision and on-device OCR remain as fallbacks.
    final IdCardOcrResult? geminiResult =
        await _readWithGemini(imageFile.path);
    if (geminiResult != null && geminiResult.hasData) {
      debugPrint(
          'ID_OCR gemini result => nationalId: ${geminiResult.nationalId}, name: ${geminiResult.fullName}, address: ${geminiResult.address}, gender: ${geminiResult.gender}, birth: ${geminiResult.birthDate}, expiry: ${geminiResult.expiryDate}');
      return geminiResult;
    }

    // Google Vision reads Arabic cards far better than the on-device engines,
    // so try it next; the on-device pipeline below is the fallback.
    final String? cloudText = await _readWithGoogleVision(imageFile.path);
    if (cloudText != null && cloudText.trim().isNotEmpty) {
      final IdCardOcrResult cloud = buildSmartResult(
        readings: [cloudText],
        nameReadings: [cloudText],
      );
      debugPrint(
          'ID_OCR cloud result => nationalId: ${cloud.nationalId}, name: ${cloud.fullName}, address: ${cloud.address}, gender: ${cloud.gender}, birth: ${cloud.birthDate}, expiry: ${cloud.expiryDate}');
      if (cloud.nationalId != null ||
          cloud.expiryDate != null ||
          (cloud.fullName?.isNotEmpty ?? false)) {
        return cloud;
      }
      debugPrint('ID_OCR cloud text had no ID fields, trying on-device OCR');
    }

    final upright = await _uprightCard(imageFile.path);
    try {
      final TemplateFields zoned = await IdCardTemplateReader.read(upright.path);
      if (zoned.hasUseful) {
        final IdCardOcrResult result = _resultFromTemplate(zoned);
        debugPrint(
            'OCR_RESULT => nationalId: ${result.nationalId}, name: ${result.fullName}, address: ${result.address}, gender: ${result.gender}, expiryDate: ${result.expiryDate}');
        return result;
      }
      if (!config.enableTesseractAra || upright.firstText.isEmpty) {
        return const IdCardOcrResult();
      }
      final IdCardOcrResult fallback = buildSmartResult(
        readings: [upright.firstText],
        nameReadings: [upright.firstText],
      );
      debugPrint(
          'OCR_RESULT fallback => nationalId: ${fallback.nationalId}, name: ${fallback.fullName}, address: ${fallback.address}, gender: ${fallback.gender}, expiryDate: ${fallback.expiryDate}');
      return fallback;
    } finally {
      for (final p in upright.temps) {
        if (p != imageFile.path) {
          try {
            await File(p).delete();
          } catch (_) {}
        }
      }
    }
  }

  static const String _geminiIdPrompt = '''
Extract the visible fields from this Egyptian National ID card image (front or back) and return ONLY a valid JSON object with these exact keys:
{
  "national_id": "14-digit national ID using Western digits 0-9, or null",
  "first_name": "first name in Arabic, or null",
  "rest_name": "father, grandfather, and family names in Arabic, or null",
  "address": "complete residential address in Arabic (combine all address lines: street/building, district/center, governorate — never return only a number like 6), or null",
  "gender": "male or female, or null",
  "birth_date": "YYYY-MM-DD, or null",
  "issue_date": "YYYY-MM-DD, or null",
  "expiry_date": "YYYY-MM-DD, or null",
  "factory_number": "alphanumeric factory/serial code (e.g. AB1234567), or null",
  "raw_text": "all visible text on the card line by line"
}
Rules:
- Convert any Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩) in national_id and dates to Western digits (0-9).
- Do not guess or invent any field that is not clearly visible on the card; use null instead.
''';

  static Future<List<int>> _prepareJpegBytes(String imagePath) async {
    final List<int> original = await File(imagePath).readAsBytes();
    // A smaller JPEG uploads fast and is still sharp enough to read.
    final img.Image? scaled = CardImagePreprocessor.decodeAndScale(
      original,
      minWidth: 1200,
      maxWidth: 1800,
    );
    return scaled == null ? original : img.encodeJpg(scaled, quality: 90);
  }

  /// Same Gemini read, for testing.
  @visibleForTesting
  static Future<IdCardOcrResult?> readWithGemini(String imagePath,
          {String? apiKey}) =>
      _readWithGemini(imagePath, apiKey: apiKey);

  static Future<IdCardOcrResult?> _readWithGemini(String imagePath,
      {String? apiKey}) async {
    apiKey ??= AppConstants.geminiApiKey;
    if (apiKey.isEmpty) return null;
    try {
      final List<int> bytes = await _prepareJpegBytes(imagePath);
      final Uri uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/${AppConstants.geminiModel}:generateContent?key=$apiKey',
      );
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {
                      'inlineData': {
                        'mimeType': 'image/jpeg',
                        'data': base64Encode(bytes),
                      }
                    },
                    {'text': _geminiIdPrompt},
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.0,
                'responseMimeType': 'application/json',
              },
            }),
          )
          .timeout(const Duration(seconds: 25));

      debugPrint('ID_OCR gemini status: ${response.statusCode}');
      if (response.statusCode != 200) {
        debugPrint('ID_OCR gemini error: ${response.body}');
        return null;
      }
      final dynamic decoded = jsonDecode(response.body);
      final String? text = decoded['candidates']?[0]?['content']?['parts']?[0]
              ?['text']
          ?.toString();
      if (text == null || text.trim().isEmpty) return null;
      debugPrint('ID_OCR gemini text:\n$text');
      return parseGeminiJson(text);
    } catch (e) {
      debugPrint('ID_OCR gemini failed: $e');
      return null;
    }
  }

  @visibleForTesting
  static IdCardOcrResult? parseGeminiJson(String rawResponseText) {
    try {
      String cleaned = rawResponseText.trim();
      if (cleaned.startsWith('```')) {
        cleaned = cleaned
            .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
            .replaceFirst(RegExp(r'\s*```$'), '')
            .trim();
      }
      final dynamic parsed = jsonDecode(cleaned);
      if (parsed is! Map<String, dynamic>) return null;

      String? strField(String key) {
        final v = parsed[key]?.toString().trim();
        if (v == null || v.isEmpty || v.toLowerCase() == 'null') return null;
        return v;
      }

      DateTime? dateField(String key) {
        final raw = strField(key);
        if (raw == null) return null;
        final normalized = normalizeDigits(raw);
        return DateTime.tryParse(normalized);
      }

      final String rawText = strField('raw_text') ?? '';
      final IdCardOcrResult? fallback = rawText.isEmpty
          ? null
          : buildSmartResult(readings: [rawText], nameReadings: [rawText]);

      String? nationalId = strField('national_id');
      if (nationalId != null) {
        nationalId = normalizeDigits(nationalId).replaceAll(RegExp(r'\D'), '');
        if (!isPlausibleEgyptianNationalId(nationalId)) {
          nationalId = null;
        }
      }
      nationalId ??= fallback?.nationalId;

      final String? firstName = strField('first_name') ?? fallback?.firstName;
      final String? restName = strField('rest_name') ?? fallback?.restName;
      final String fullName = [firstName, restName]
          .whereType<String>()
          .where((p) => p.isNotEmpty)
          .join(' ');
      final String? rawAddress = strField('address');
      final String? fallbackAddress =
          _isPlausibleAddress(fallback?.address) ? fallback?.address : null;
      final String? address =
          _isPlausibleAddress(rawAddress) ? rawAddress : fallbackAddress;

      String? gender = strField('gender')?.toLowerCase();
      if (gender == 'ذكر') {
        gender = 'male';
      } else if (gender == 'أنثى' || gender == 'انثى') {
        gender = 'female';
      } else if (gender != 'male' && gender != 'female') {
        gender = null;
      }
      gender ??= fallback?.gender ??
          (nationalId == null ? null : genderFromNationalId(nationalId));

      final DateTime? birthDate = dateField('birth_date') ??
          fallback?.birthDate ??
          (nationalId == null
              ? null
              : EgyptianIdFieldExtractor.birthDateFromNationalId(nationalId));
      final DateTime? issueDate = dateField('issue_date') ?? fallback?.issueDate;
      final DateTime? expiryDate =
          dateField('expiry_date') ?? fallback?.expiryDate;
      final String? factoryNumber =
          strField('factory_number') ?? fallback?.factoryNumber;

      final result = IdCardOcrResult(
        nationalId: nationalId,
        birthDate: birthDate,
        issueDate: issueDate,
        expiryDate: expiryDate,
        fullName: fullName.isEmpty ? fallback?.fullName : fullName,
        firstName: firstName,
        restName: restName,
        address: address,
        gender: gender,
        factoryNumber: factoryNumber,
        allIds: fallback?.allIds ??
            (nationalId == null ? const [] : [nationalId]),
        phoneNumbers: fallback?.phoneNumbers ?? const [],
        dates: fallback?.dates ?? const [],
        serialNumbers: fallback?.serialNumbers ?? const [],
        otherLines: fallback?.otherLines ?? const [],
        rawText: rawText,
      );
      return result.hasData ? result : null;
    } catch (e) {
      debugPrint('ID_OCR gemini JSON parse failed: $e');
      return null;
    }
  }

  static bool _isPlausibleAddress(String? value) {
    if (value == null) return false;
    return RegExp(r'[\u0621-\u064Aa-zA-Z]').allMatches(value).length >= 3;
  }

  /// Same Google Vision read, for the live test in test/.
  @visibleForTesting
  static Future<String?> readWithGoogleVision(String imagePath,
          {String? apiKey}) =>
      _readWithGoogleVision(imagePath, apiKey: apiKey);

  /// Sends the card photo to Google Cloud Vision (document text detection)
  /// and returns the text it reads, or null if the call fails.
  static Future<String?> _readWithGoogleVision(String imagePath,
      {String? apiKey}) async {
    apiKey ??= AppConstants.idCardVisionApiKey;
    if (apiKey.isEmpty) return null;
    try {
      final List<int> bytes = await _prepareJpegBytes(imagePath);

      final response = await http
          .post(
            Uri.parse(
                'https://vision.googleapis.com/v1/images:annotate?key=$apiKey'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'requests': [
                {
                  'image': {'content': base64Encode(bytes)},
                  'features': [
                    {'type': 'DOCUMENT_TEXT_DETECTION'}
                  ],
                  'imageContext': {
                    'languageHints': ['ar', 'en']
                  },
                }
              ]
            }),
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('ID_OCR cloud status: ${response.statusCode}');
      if (response.statusCode != 200) {
        debugPrint('ID_OCR cloud error: ${response.body}');
        return null;
      }
      final dynamic decoded = jsonDecode(response.body);
      final dynamic first = decoded['responses']?[0];
      if (first?['error'] != null) {
        debugPrint('ID_OCR cloud error: ${first['error']}');
        return null;
      }
      final String text = first?['fullTextAnnotation']?['text']?.toString() ??
          first?['textAnnotations']?[0]?['description']?.toString() ??
          '';
      debugPrint('ID_OCR cloud text:\n$text');
      return text;
    } catch (e) {
      debugPrint('ID_OCR cloud failed: $e');
      return null;
    }
  }

  static IdCardOcrResult _resultFromTemplate(TemplateFields fields) {
    final String name = [fields.firstName, fields.restName]
        .whereType<String>()
        .where((part) => part.trim().isNotEmpty)
        .join(' ');
    final DateTime? birthDate = fields.nationalId == null
        ? null
        : EgyptianIdFieldExtractor.birthDateFromNationalId(fields.nationalId!);
    return IdCardOcrResult(
      nationalId: fields.nationalId,
      birthDate: birthDate,
      expiryDate: fields.expiryDate,
      fullName: name.isEmpty ? null : name,
      firstName: fields.firstName,
      restName: fields.restName,
      address: fields.address,
      gender: fields.gender,
      rawText: fields.rawText,
    );
  }

  /// Picks the 14-digit ID that more than one reading agrees on.
  /// A longer noisy digit run is ignored instead of being sliced into a
  /// different, but still plausible, national ID.
  static String? voteNationalId(List<String> texts, {DateTime? now}) {
    final Map<String, int> votes = {};
    for (final text in texts) {
      for (final id in exactNationalIds(text, now: now)) {
        votes[id] = (votes[id] ?? 0) + 1;
      }
    }
    if (votes.isEmpty) return null;
    int score(String id) {
      var value = (votes[id] ?? 0) * 10;
      if (_governorateCodes.contains(id.substring(7, 9))) value += 3;
      return value;
    }

    return votes.keys.reduce((a, b) => score(a) >= score(b) ? a : b);
  }

  static List<String> exactNationalIds(String text, {DateTime? now}) {
    final String normalized = normalizeDigits(text);
    final Set<String> ids = {};
    for (final match
        in RegExp(r'(?<!\d)[23]\d{13}(?!\d)').allMatches(normalized)) {
      final String candidate = match.group(0)!;
      if (isPlausibleEgyptianNationalId(candidate, now: now)) ids.add(candidate);
    }
    for (final match
        in RegExp(r'(?<!\d)[23](?:[ \t\-]\d|\d){13}(?!\d)').allMatches(normalized)) {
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

  static const Set<String> _localityWords = {
    'مركز',
    'قسم',
    'محافظة',
    'مدينة',
    'حي',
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
  };

  static const Set<String> _shortNameWords = {'بن', 'ابو', 'أبو'};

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

  static String? extractArabicName(String text) => parseNameAndAddress(text).name;

  static String? extractAddress(String text, {String? name}) {
    final String? address = parseNameAndAddress(text).address;
    if (address == null) return null;
    if (name != null && address.trim() == name.trim()) return null;
    return address;
  }

  static ({String? name, String? firstName, String? restName, String? address})
      parseNameAndAddress(String text) {
    final res = ArabicNameAddressExtractor.parseNameAndAddress(text);
    return (
      name: res.name,
      firstName: res.firstName,
      restName: res.restName,
      address: res.address,
    );
  }

  /// The residence is the street line plus the مركز / قسم line under it.
  /// A locality line that already contains the street stays one line, so the
  /// name above it is not swallowed.
  static int? _addressStart(List<_CardLine> lines) {
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].header || !_isLocality(lines[i])) continue;
      if (i > 0 && !_isStreet(lines[i])) {
        final _CardLine previous = lines[i - 1];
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

  static bool _isLocality(_CardLine line) =>
      line.words.any(_localityWords.contains);

  static bool _isStreet(_CardLine line) {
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

  static ({String? name, String? firstName, String? restName, String? address})
      _bestNameAndAddress(List<String> readings) {
    final res = ArabicNameAddressExtractor.fuseReadings(fullReadings: readings);
    return (
      name: res.name,
      firstName: res.firstName,
      restName: res.restName,
      address: res.address,
    );
  }

  static _CardLine? _classifyLine(String raw) {
    final int digitCount = RegExp(r'[0-9٠-٩۰-۹]').allMatches(raw).length;
    final String cleaned = raw
        .replaceAll(RegExp(r'[^\u0600-\u06FF\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    final List<String> words = cleaned.split(' ').where((word) {
      if (word.length >= 3) return true;
      return _shortNameWords.contains(word) ||
          word == 'ش' ||
          word == 'شر' ||
          word == 'شن';
    }).toList();
    if (words.isEmpty) return null;
    final bool header = words.any(_headerWords.contains);
    final bool religionOrGender = words.any((word) =>
        word == 'ذكر' ||
        word == 'أنثى' ||
        word == 'انثى' ||
        word == 'مسلم' ||
        word == 'مسلمة' ||
        word == 'مسيحي' ||
        word == 'مسيحية');
    final bool address = words.any(_addressWords.contains) ||
        RegExp(r'(^|\s)ش(\s|$)').hasMatch(cleaned);
    final bool number = digitCount >= 8;
    final bool isName = !header &&
        !religionOrGender &&
        !address &&
        !number &&
        words.isNotEmpty &&
        words.length <= 4 &&
        words.every((word) => word.length >= 3 || _shortNameWords.contains(word));
    return _CardLine(
      words: words,
      isName: isName,
      address: address,
      header: header,
      religionOrGender: religionOrGender,
      number: number,
    );
  }

  static Future<String> _readText(
    String path, {
    bool digitsOnly = false,
    String psm = '6',
    String language = 'ara',
  }) async {
    final out = await TesseractOcrEngine()
        .recognize(path, psm: psm, language: language);
    return out.text;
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

    for (final id in exactNationalIds(normalized, now: now)) {
      consider(id, 100);
    }

    if (scores.isEmpty) return null;
    return scores.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  static DateTime? extractExpiryDate(String text, {DateTime? now}) {
    final List<DateTime> candidates = [];
    final DateTime today = now ?? DateTime.now();

    final ymdRegex =
        RegExp(r'(20\d{2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})');
    for (final m in ymdRegex.allMatches(text)) {
      final dt = _validDate(
        int.tryParse(m.group(1)!),
        int.tryParse(m.group(2)!),
        int.tryParse(m.group(3)!),
      );
      if (dt != null) candidates.add(dt);
    }

    final dmyRegex =
        RegExp(r'(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*(20\d{2})');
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
    if (future.isEmpty) return null;
    future.sort();
    return future.last;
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

  static IdCardOcrResult buildSmartResult({
    required List<String> readings,
    List<String>? nameReadings,
    List<String> nameRegionReadings = const [],
    List<String> addressRegionReadings = const [],
    List<OcrEngineOutput>? engineOutputs,
    DateTime? now,
  }) {
    final List<String> effectiveNameReadings = nameReadings ?? readings;
    final List<OcrEngineOutput> effectiveOutputs = engineOutputs ??
        readings
            .map((r) =>
                OcrEngineOutput(engineId: 'text', text: r, baseWeight: 1.0))
            .toList();

    final parsed = ArabicNameAddressExtractor.fuseReadings(
      fullReadings: effectiveNameReadings,
      nameRegionReadings: nameRegionReadings,
      addressRegionReadings: addressRegionReadings,
    );
    final fusedId = OcrResultFusion.fuseNationalId(effectiveOutputs, now: now);
    final String? nationalId = fusedId.value ?? voteNationalId(readings, now: now);
    final DateTime? birthDate = nationalId == null
        ? null
        : EgyptianIdFieldExtractor.birthDateFromNationalId(nationalId, now: now);
    final String? gender = genderFromText(effectiveNameReadings.join('\n')) ??
        (nationalId == null ? null : genderFromNationalId(nationalId));
    final String joinedNormalized = normalizeDigits(readings.join('\n'));
    final DateTime? expiryDate = extractExpiryDate(joinedNormalized, now: now);
    final DateTime? issueDate = EgyptianIdFieldExtractor.extractIssueDate(
      joinedNormalized,
      birthDate: birthDate,
      expiryDate: expiryDate,
      now: now,
    );
    final fusedFactory = OcrResultFusion.fuseFactoryNumber(effectiveOutputs);
    final List<String> allIds =
        extractAllIds(joinedNormalized, nationalId: nationalId);
    final List<String> phoneNumbers =
        extractPhoneNumbers(joinedNormalized, excludeIds: allIds);
    final List<String> dates =
        extractAllDates(joinedNormalized, nationalId: nationalId);
    final List<String> serialNumbers = extractSerialNumbers(joinedNormalized);
    final String? factoryNumber =
        fusedFactory.value ?? (serialNumbers.isNotEmpty ? serialNumbers.first : null);
    final List<String> otherLines = extractOtherLines(
      readings,
      excludeValues: [
        if (parsed.firstName != null) parsed.firstName!,
        if (parsed.restName != null) parsed.restName!,
        if (parsed.name != null) parsed.name!,
        if (parsed.address != null) parsed.address!,
        ...allIds,
        ...phoneNumbers,
        ...serialNumbers,
      ],
    );

    final Map<String, double> confidences = {
      if (nationalId != null) 'national_id': fusedId.confidence,
      if (parsed.name != null) 'name': (parsed.restName != null ? 0.85 : 0.65),
      if (parsed.address != null) 'address': 0.75,
      if (birthDate != null) 'birth_date': fusedId.confidence,
      if (expiryDate != null) 'expiry_date': 0.80,
      if (issueDate != null) 'issue_date': 0.75,
      if (factoryNumber != null) 'factory_number': fusedFactory.confidence,
    };

    return IdCardOcrResult(
      nationalId: nationalId,
      birthDate: birthDate,
      issueDate: issueDate,
      expiryDate: expiryDate,
      fullName: parsed.name,
      firstName: parsed.firstName,
      restName: parsed.restName,
      address: parsed.address,
      gender: gender,
      factoryNumber: factoryNumber,
      allIds: allIds,
      phoneNumbers: phoneNumbers,
      dates: dates,
      serialNumbers: serialNumbers,
      otherLines: otherLines,
      fieldConfidences: confidences,
      rawText: readings.join('\n'),
    );
  }

  static List<String> extractAllIds(String normalizedText, {String? nationalId}) {
    final Set<String> ids = {};
    if (nationalId != null && nationalId.isNotEmpty) ids.add(nationalId);
    for (final m in RegExp(r'(?<!\d)\d{8,20}(?!\d)').allMatches(normalizedText)) {
      final val = m.group(0)!;
      // Skip 11-digit Egyptian mobile numbers starting with 01
      if (RegExp(r'^01[0125]\d{8}$').hasMatch(val)) continue;
      ids.add(val);
    }
    return ids.toList();
  }

  static List<String> extractPhoneNumbers(String normalizedText,
      {List<String> excludeIds = const []}) {
    final Set<String> phones = {};
    final phoneRegex = RegExp(
        r'(?:\+?20\s?|0)1[0125][\d\s\-]{8,10}|(?:\+\d{1,3}[\s\-]?)?\(?\d{2,4}\)?[\s\-]?\d{3,4}[\s\-]?\d{3,4}');
    for (final m in phoneRegex.allMatches(normalizedText)) {
      final raw = m.group(0)!.trim();
      final digits = raw.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 9 || digits.length > 14) continue;
      if (excludeIds.contains(digits)) continue;
      if (isPlausibleEgyptianNationalId(digits)) continue;
      phones.add(raw.replaceAll(RegExp(r'\s+'), ' '));
    }
    return phones.toList();
  }

  static List<String> extractAllDates(String normalizedText, {String? nationalId}) {
    final Set<String> dates = {};
    String fmt(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

    if (nationalId != null && isPlausibleEgyptianNationalId(nationalId)) {
      final int century = nationalId[0] == '2' ? 1900 : 2000;
      final int year = century + int.parse(nationalId.substring(1, 3));
      final int month = int.parse(nationalId.substring(3, 5));
      final int day = int.parse(nationalId.substring(5, 7));
      final birth = _calendarDate(year, month, day);
      if (birth != null) dates.add(fmt(birth));
    }

    final ymdRegex = RegExp(
        r'((?:19|20)\d{2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})');
    for (final m in ymdRegex.allMatches(normalizedText)) {
      final dt = _calendarDate(int.tryParse(m.group(1)!),
          int.tryParse(m.group(2)!), int.tryParse(m.group(3)!));
      if (dt != null) dates.add(fmt(dt));
    }

    final dmyRegex = RegExp(
        r'(\d{1,2})\s*[/\-.,،\\|\s]\s*(\d{1,2})\s*[/\-.,،\\|\s]\s*((?:19|20)\d{2})');
    for (final m in dmyRegex.allMatches(normalizedText)) {
      final dt = _calendarDate(int.tryParse(m.group(3)!),
          int.tryParse(m.group(2)!), int.tryParse(m.group(1)!));
      if (dt != null) dates.add(fmt(dt));
    }
    return dates.toList();
  }

  static List<String> extractSerialNumbers(String normalizedText) {
    final Set<String> serials = {};
    for (final m in RegExp(r'\b[A-Za-z]{1,4}[\-]?\d{4,12}\b')
        .allMatches(normalizedText)) {
      serials.add(m.group(0)!);
    }
    return serials.toList();
  }

  static List<String> extractOtherLines(
    List<String> readings, {
    List<String> excludeValues = const [],
  }) {
    final Set<String> seen = {};
    final List<String> result = [];
    final Set<String> excludedNormalized = excludeValues
        .map((e) => normalizeDigits(e).trim())
        .where((e) => e.isNotEmpty)
        .toSet();

    for (final reading in readings) {
      for (final raw in reading.split(RegExp(r'[\r\n]+'))) {
        final String line = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (line.length < 2) continue;
        // Skip pure punctuation / single noisy symbols
        if (!RegExp(r'[\u0600-\u06FFa-zA-Z0-9٠-٩]').hasMatch(line)) continue;
        final String norm = normalizeDigits(line);
        if (excludedNormalized.contains(norm)) continue;
        if (seen.add(norm)) {
          result.add(line);
        }
      }
    }
    return result;
  }
}

extension on ({String? name, String? firstName, String? restName, String? address}) {
  String get fullNameOrEmpty => name ?? '';
}

class _CardLine {
  final List<String> words;
  final bool isName;
  final bool address;
  final bool header;
  final bool religionOrGender;
  final bool number;

  const _CardLine({
    required this.words,
    required this.isName,
    required this.address,
    required this.header,
    required this.religionOrGender,
    required this.number,
  });
}
