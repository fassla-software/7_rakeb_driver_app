import 'package:flutter_test/flutter_test.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';
import 'package:ride_sharing_user_app/helper/ocr/arabic_glyph_map.dart';
import 'package:ride_sharing_user_app/helper/ocr/arabic_name_address_extractor.dart';
import 'package:ride_sharing_user_app/helper/ocr/id_card_template_reader.dart';

void main() {
  group('IdCardOcrHelper', () {
    test('normalizes Arabic-Indic digits and extracts 14-digit Egyptian ID', () {
      const sampleFront = '''
        جمهورية مصر العربية
        بطاقة تحقيق الشخصية
        الرقم القومي
        ٢٩٨٠١٠١١٢٣٤٥٦٧
      ''';
      final normalized = IdCardOcrHelper.normalizeDigits(sampleFront);
      expect(IdCardOcrHelper.extractNationalId(normalized), '29801011234567');
    });

    test('extracts latest expiry date from Arabic-Indic back of ID', () {
      const sampleBack = '''
        صدرت في ٢٠٢٢/٠٥/١٤
        البطاقة سارية حتى ٢٠٢٩/٠٥/١٤
      ''';
      final normalized = IdCardOcrHelper.normalizeDigits(sampleBack);
      final expiry = IdCardOcrHelper.extractExpiryDate(normalized);
      expect(expiry, DateTime(2029, 5, 14));
    });

    test('extracts expiry date in DD/MM/YYYY format', () {
      const sample = 'Issue: 10-01-2020  Expiry: 09/01/2027';
      final expiry = IdCardOcrHelper.extractExpiryDate(sample);
      expect(expiry, DateTime(2027, 1, 9));
    });

    test('rejects an invalid 14-digit run and keeps the real national ID', () {
      const sample = '''
        39999999999999
        الرقم القومي 29801011234567
        01012345678
      ''';
      expect(
        IdCardOcrHelper.extractNationalId(
          sample,
          now: DateTime(2026, 12, 6),
        ),
        '29801011234567',
      );
    });

    test('does not treat the national ID digits as an expiry date', () {
      expect(
        IdCardOcrHelper.extractExpiryDate('29801011234567'),
        isNull,
      );
      expect(
        IdCardOcrHelper.extractExpiryDate(
          '32001011512345  البطاقة سارية حتى 2031/05/14',
          now: DateTime(2026, 12, 6),
        ),
        DateTime(2031, 5, 14),
      );
    });

    test('does not slice a longer digit run into a different national id', () {
      expect(IdCardOcrHelper.extractNationalId('298010112345679'), isNull);
    });

    test('reads the address printed under the name', () {
      const sample = '''
        جمهورية مصر العربية
        بطاقة تحقيق الشخصية
        محمد
        أحمد
        علي
        حسن
        ١٢ شارع التحرير
        قسم قصر النيل
        الرقم القومي
        29801011234567
      ''';
      final parsed = IdCardOcrHelper.parseNameAndAddress(sample);
      expect(parsed.firstName, 'محمد');
      expect(parsed.restName, 'أحمد علي حسن');
      expect(parsed.name, 'محمد أحمد علي حسن');
      expect(parsed.address, '١٢ شارع التحرير قسم قصر النيل');
    });

    test('keeps the street out of the name when it sits above مركز', () {
      const misread = '''
        شن كير الشيادين
        مركز ابشواى - الفهوم
      ''';
      final parsed = IdCardOcrHelper.parseNameAndAddress(misread);
      expect(parsed.firstName, isNull);
      expect(parsed.restName, isNull);
      expect(parsed.address, 'شن كير الشيادين مركز ابشواى الفهوم');

      const streetUnderName = '''
        أسادم
        ش كفر الصيادين
        مركز ابشواى - الفيوم
      ''';
      final second = IdCardOcrHelper.parseNameAndAddress(streetUnderName);
      expect(second.firstName, 'أسادم');
      expect(second.restName, isNull);
      expect(second.address, 'ش كفر الصيادين مركز ابشواى الفيوم');
    });

    test('reads first name, the rest on the next line, then two address lines', () {
      const sample = '''
        محمد
        أحمد علي حسن
        ش كفر الصيادين
        مركز ابشواي - الفيوم
      ''';
      final parsed = IdCardOcrHelper.parseNameAndAddress(sample);
      expect(parsed.firstName, 'محمد');
      expect(parsed.restName, 'أحمد علي حسن');
      expect(parsed.address, 'ش كفر الصيادين مركز ابشواي الفيوم');
    });

    test('reads the card template fields: first name, rest of name, residence', () {
      const sample = '''
        بطاقة تحقيق الشخصية
        محمد
        أحمد علي حسن
        ١٢ شارع التحرير قسم النيل
        الرقم القومي
        29801011234567
      ''';
      final parsed = IdCardOcrHelper.parseNameAndAddress(sample);
      expect(parsed.firstName, 'محمد');
      expect(parsed.restName, 'أحمد علي حسن');
      expect(parsed.address, '١٢ شارع التحرير قسم النيل');
    });

    test('reads ذكر and أنثى from the card text', () {
      expect(IdCardOcrHelper.genderFromText('النوع\nذكر'), 'male');
      expect(IdCardOcrHelper.genderFromText('النوع أنثى'), 'female');
    });

    test('joins the name when the card prints it on separate lines', () {
      const sample = '''
        جمهورية مصر العربية
        بطاقة تحقيق الشخصية
        محمد
        أحمد
        علي
        حسن
        الرقم القومي
        29801011234567
        شارع النصر مدينة نصر
      ''';
      expect(IdCardOcrHelper.extractArabicName(sample), 'محمد أحمد علي حسن');
    });

    test('extracts the Arabic name and skips the card labels', () {
      const sample = '''
        جمهورية مصر العربية
        بطاقة تحقيق الشخصية
        محمد أحمد علي حسن
        الرقم القومي
        29801011234567
      ''';
      expect(IdCardOcrHelper.extractArabicName(sample), 'محمد أحمد علي حسن');
    });

    test('prints the national id with Arabic-Indic digits', () {
      expect(
        IdCardOcrHelper.toArabicIndicDigits('29801011234567'),
        '٢٩٨٠١٠١١٢٣٤٥٦٧',
      );
    });

    test('reads gender from digit 13 of the national id', () {
      expect(IdCardOcrHelper.genderFromNationalId('29801011234567'), 'female');
      expect(IdCardOcrHelper.genderFromNationalId('29801011234517'), 'male');
    });

    test('rejects a 14-digit number whose embedded birth date is impossible', () {
      expect(
        IdCardOcrHelper.isPlausibleEgyptianNationalId(
          '39999999999999',
          now: DateTime(2026, 12, 6),
        ),
        isFalse,
      );
      expect(
        IdCardOcrHelper.isPlausibleEgyptianNationalId(
          '29801011234567',
          now: DateTime(2026, 12, 6),
        ),
        isTrue,
      );
    });

    test('extracts spaced 14-digit national ID on same row as birth date', () {
      const sample = '١٩٩٨/٠١/٠١   ٢٩٨٠١٠١ ١٢٣٤٥٦٧';
      expect(
        IdCardOcrHelper.extractNationalId(sample, now: DateTime(2026, 12, 6)),
        '29801011234567',
      );
    });

    test('extracts expiry date with noisy OCR separators', () {
      const sample = 'تاريخ الانتهاء ٢٠٢٩،٠٥،١٤';
      expect(
        IdCardOcrHelper.extractExpiryDate(
          IdCardOcrHelper.normalizeDigits(sample),
          now: DateTime(2026, 12, 6),
        ),
        DateTime(2029, 5, 14),
      );
    });

    test('buildSmartResult extracts phones, serials, dates, and extra lines', () {
      const sample = '''
        محمد
        أحمد علي
        ١٥ شارع النصر
        مدينة نصر القاهرة
        ٢٩٨٠١٠١١٢٣٤٥٦٧
        LO2579572
        01012345678
        مهندس برمجيات
        2029/05/14
      ''';
      final result = IdCardOcrHelper.buildSmartResult(readings: [sample]);
      expect(result.firstName, 'محمد');
      expect(result.restName, 'أحمد علي');
      expect(result.nationalId, '29801011234567');
      expect(result.serialNumbers, contains('LO2579572'));
      expect(result.phoneNumbers, contains('01012345678'));
      expect(result.dates, containsAll(['1998-01-01', '2029-05-14']));
      expect(result.otherLines, contains('مهندس برمجيات'));
    });

    test('preserves 2-letter Arabic names, حي locality, and street numbers', () {
      const sample = '''
        طه
        محمد علي حسن
        ٢٤ شارع مصطفى النحاس
        حي الزهور القاهرة
      ''';
      final res = ArabicNameAddressExtractor.parseNameAndAddress(sample);
      expect(res.firstName, 'طه');
      expect(res.restName, 'محمد علي حسن');
      expect(res.address, '٢٤ شارع مصطفى النحاس حي الزهور القاهرة');
    });

    test('strips card labels on same line and parses address without keywords', () {
      const sample = '''
        الاسم مي
        إبراهيم محمود
        ١٥ الزهور
        الفيوم
      ''';
      final res = ArabicNameAddressExtractor.parseNameAndAddress(sample);
      expect(res.firstName, 'مي');
      expect(res.restName, 'إبراهيم محمود');
      expect(res.address, '١٥ الزهور الفيوم');
    });

    test('fuses independent name/address region readings by cross-variant agreement', () {
      final fused = ArabicNameAddressExtractor.fuseReadings(
        fullReadings: ['بطاقة تحقيق الشخصية'],
        nameRegionReadings: [
          'فاروق\nأحمد علي محمد',
          'فاروق\nأحمد علي محمد',
          'ف ر ق\nأحمد',
        ],
        addressRegionReadings: [
          '١٢ شارع التحرير\nقسم الدقي الجيزة',
          '١٢ شارع التحرير\nقسم الدقي الجيزة',
          'ا س ع',
        ],
      );
      expect(fused.firstName, 'فاروق');
      expect(fused.restName, 'أحمد علي محمد');
      expect(fused.address, '١٢ شارع التحرير قسم الدقي الجيزة');
    });
  });

  group('Arabic glyph map and card template', () {
    const String spacedNid = '٣ ٠ ٢ ٠ ٣ ٢ ١ ٢ ٣ ٠ ٠ ٧ ٣ ٢';

    test('maps Arabic-Indic digits to the same Western digits and back', () {
      expect(ArabicGlyphMap.collectWesternDigits(spacedNid), '30203212300732');
      expect(ArabicGlyphMap.collectWesternDigits('30203212300732'), '30203212300732');
      expect(
        ArabicGlyphMap.toArabicIndic('30203212300732'),
        '٣٠٢٠٣٢١٢٣٠٠٧٣٢',
      );
      expect(ArabicGlyphMap.digitToWestern.length, 30);
    });

    test('drops the Latin factory number and keeps the Arabic name', () {
      expect(IdCardTemplateReader.fieldLine('L02579572'), isNull);
      expect(IdCardTemplateReader.fieldLine('اسلام'), 'اسلام');
      expect(IdCardTemplateReader.fieldLine('محمد السيد حسن'), 'محمد السيد حسن');
    });

    test('reads the front template into separate fields', () {
      final fields = IdCardTemplateReader.assembleFront(
        firstNameText: 'اسلام',
        restNameText: 'محمد السيد حسن',
        addressLine1: 'ش كفر الصيادين',
        addressLine2: 'مركز ابشواى - الفيوم',
        nationalIdText: spacedNid,
        now: DateTime(2026, 12, 8),
      );
      expect(fields.firstName, 'اسلام');
      expect(fields.restName, 'محمد السيد حسن');
      expect(fields.address, 'ش كفر الصيادين مركز ابشواى الفيوم');
      expect(fields.nationalId, '30203212300732');
      expect(fields.gender, 'male');
      expect(fields.expiryDate, isNull);
    });

    test('does not treat the birth date as the expiry or the national id', () {
      expect(
        IdCardTemplateReader.nationalIdFromGlyphs('٢٠٠٢/٠٣/٢١'),
        isNull,
      );
      expect(
        IdCardTemplateReader.expiryFromZone(
          '٢٠٠٢/٠٣/٢١',
          now: DateTime(2026, 12, 8),
        ),
        isNull,
      );
      expect(
        IdCardTemplateReader.nationalIdFromGlyphs(
          '٢٠٠٢/٠٣/٢١ $spacedNid',
          now: DateTime(2026, 12, 8),
        ),
        '30203212300732',
      );
    });

    test('reads gender and expiry from the back template', () {
      final fields = IdCardTemplateReader.assembleBack(
        genderText: 'ذكر',
        expiryText: 'البطاقة سارية حتى ٢٠٣٢/١٢/٣١',
        now: DateTime(2026, 12, 8),
      );
      expect(fields.gender, 'male');
      expect(fields.expiryDate, DateTime(2032, 12, 31));
      expect(
        IdCardTemplateReader.genderFromZone('أنثى'),
        'female',
      );
    });
  });

  group('Gemini JSON parsing', () {
    test('parses structured Egyptian ID JSON with Arabic-Indic digits', () {
      const jsonText = '''
```json
{
  "national_id": "٣٠٢٠٣٢١٢٣٠٠٧٣٢",
  "first_name": "أحمد",
  "rest_name": "محمد علي حسن",
  "address": "١٥ شارع التحرير الدقي الجيزة",
  "gender": "ذكر",
  "birth_date": null,
  "issue_date": "2023-05-01",
  "expiry_date": "٢٠٣٠-٠٥-٠١",
  "factory_number": "AB1234567",
  "raw_text": "جمهورية مصر العربية\\nبطاقة تحقيق الشخصية"
}
```
''';
      final result = IdCardOcrHelper.parseGeminiJson(jsonText);
      expect(result, isNotNull);
      expect(result!.nationalId, '30203212300732');
      expect(result.firstName, 'أحمد');
      expect(result.restName, 'محمد علي حسن');
      expect(result.fullName, 'أحمد محمد علي حسن');
      expect(result.address, '١٥ شارع التحرير الدقي الجيزة');
      expect(result.gender, 'male');
      expect(result.birthDate, DateTime(2002, 3, 21));
      expect(result.issueDate, DateTime(2023, 5, 1));
      expect(result.expiryDate, DateTime(2030, 5, 1));
      expect(result.factoryNumber, 'AB1234567');
    });

    test('returns null on invalid or empty JSON', () {
      expect(IdCardOcrHelper.parseGeminiJson('not json'), isNull);
      expect(IdCardOcrHelper.parseGeminiJson('{}'), isNull);
    });

    test('rejects numeric-only address like 6 and falls back to raw_text', () {
      const jsonText = '''
{
  "national_id": "30203212300732",
  "first_name": "أحمد",
  "rest_name": "محمد علي",
  "address": "6",
  "raw_text": "أحمد\\nمحمد علي\\n٦ شارع التحرير الدقي الجيزة"
}
''';
      final result = IdCardOcrHelper.parseGeminiJson(jsonText);
      expect(result, isNotNull);
      expect(result!.address, isNot('6'));
      expect(result.address, contains('التحرير'));
    });
  });
}
