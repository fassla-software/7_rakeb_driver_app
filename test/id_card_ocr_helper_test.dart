import 'package:flutter_test/flutter_test.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';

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
  });
}
