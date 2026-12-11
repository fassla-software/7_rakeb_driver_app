import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ride_sharing_user_app/helper/ocr/card_image_preprocessor.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_engine.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_result_fusion.dart';

void main() {
  group('CardImagePreprocessor', () {
    test('detectCardRegion trims surrounding dark margins', () {
      // 400x300 dark background with a bright 240x150 card in the center.
      final image = img.Image(width: 400, height: 300);
      img.fill(image, color: img.ColorRgb8(18, 18, 18));
      img.fillRect(
        image,
        x1: 80,
        y1: 75,
        x2: 320,
        y2: 225,
        color: img.ColorRgb8(215, 220, 225),
      );
      // Draw dark text-like stripes inside the card.
      img.fillRect(
        image,
        x1: 120,
        y1: 110,
        x2: 280,
        y2: 120,
        color: img.ColorRgb8(25, 25, 25),
      );

      final cropped = CardImagePreprocessor.detectCardRegion(image);
      expect(cropped.width, lessThan(image.width));
      expect(cropped.height, lessThan(image.height));
      expect(cropped.width, greaterThanOrEqualTo(220));
    });

    test('suppressGlare compresses specular highlight spikes', () {
      final image = img.Image(width: 100, height: 100);
      img.fill(image, color: img.ColorRgb8(150, 150, 150));
      // Add a small bright glare spot (255).
      img.fillRect(
        image,
        x1: 45,
        y1: 45,
        x2: 52,
        y2: 52,
        color: img.ColorRgb8(255, 255, 255),
      );

      final out = CardImagePreprocessor.suppressGlare(image);
      final glarePixel = out.getPixel(48, 48).r.toInt();
      expect(glarePixel, lessThan(255));
    });

    test('applyClahe increases contrast on low-light card image', () {
      final image = img.Image(width: 160, height: 120);
      // Very dark, low-contrast card: background 45, text 25.
      img.fill(image, color: img.ColorRgb8(45, 45, 45));
      img.fillRect(
        image,
        x1: 30,
        y1: 40,
        x2: 130,
        y2: 55,
        color: img.ColorRgb8(25, 25, 25),
      );

      final enhanced = CardImagePreprocessor.applyClahe(image);
      final bg = enhanced.getPixel(10, 10).r.toInt();
      final fg = enhanced.getPixel(50, 45).r.toInt();
      expect(bg - fg, greaterThan(45 - 25));
    });

    test('buildVariants produces clahe, sharpened, and adaptive variants', () {
      final image = img.Image(width: 160, height: 120);
      img.fill(image, color: img.ColorRgb8(200, 200, 200));
      final variants = CardImagePreprocessor.buildVariants(image);
      expect(variants.length, 3);
      expect(variants.map((v) => v.variant), [
        CardPreprocessVariant.clahe,
        CardPreprocessVariant.sharpened,
        CardPreprocessVariant.adaptive,
      ]);
    });
  });

  group('OcrResultFusion & Consent', () {
    test('fuseNationalId picks majority valid ID and ignores invalid noise', () {
      final outputs = [
        const OcrEngineOutput(
          engineId: 'tesseract:ara:clahe',
          text: 'الرقم القومي ٢٩٨٠١٠١١٢٣٤٥٦٧',
          baseWeight: 1.3,
        ),
        const OcrEngineOutput(
          engineId: 'tesseract:ara:sharpened',
          text: '٢٩٨٠١٠١١٢٣٤٥٦٧',
          baseWeight: 1.3,
        ),
        const OcrEngineOutput(
          engineId: 'tesseract:ara:noisy',
          text: '39999999999999',
          baseWeight: 1.0,
        ),
      ];
      final fused = OcrResultFusion.fuseNationalId(
        outputs,
        now: DateTime(2026, 12, 7),
      );
      expect(fused.value, '29801011234567');
      expect(fused.votes, 2);
      expect(fused.confidence, greaterThan(0.5));
    });

    test('fuseNationalId returns null when no plausible ID exists', () {
      final outputs = [
        const OcrEngineOutput(
          engineId: 'tesseract:ara',
          text: '0 2 1 7 4 39999999999999',
          baseWeight: 1.0,
        ),
      ];
      final fused = OcrResultFusion.fuseNationalId(
        outputs,
        now: DateTime(2026, 12, 7),
      );
      expect(fused.value, isNull);
      expect(fused.confidence, 0);
    });

    test('CloudVisionOcrEngine blocks upload without explicit user consent',
        () async {
      final tmp = File(
          '${Directory.systemTemp.path}/ocr_consent_test_${DateTime.now().millisecondsSinceEpoch}.png');
      await tmp.writeAsBytes([1, 2, 3]);
      try {
        const engine = CloudVisionOcrEngine(
          endpoint: 'https://example.invalid/vision',
          apiKey: 'dummy',
          explicitUserConsent: false,
        );
        final res = await engine.recognize(tmp.path);
        expect(res.text, isEmpty);
      } finally {
        if (tmp.existsSync()) await tmp.delete();
      }
    });
  });
}
