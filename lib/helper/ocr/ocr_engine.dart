import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;

class OcrEngineOutput {
  final String engineId;
  final String text;
  final double baseWeight;

  const OcrEngineOutput({
    required this.engineId,
    required this.text,
    required this.baseWeight,
  });

  bool get isNotEmpty => text.trim().isNotEmpty;
}

class OcrEngineConfig {
  final bool enableTesseractAra;
  final bool enableTesseractEng;
  final bool enableMlKitLatin;

  /// Cloud OCR is strictly opt-in and disabled by default.
  /// Never upload National ID images without explicit user consent.
  final bool enableCloudOcr;
  final bool explicitUserConsent;
  final String? cloudVisionEndpoint;
  final String? cloudVisionApiKey;

  const OcrEngineConfig({
    this.enableTesseractAra = true,
    this.enableTesseractEng = true,
    this.enableMlKitLatin = true,
    this.enableCloudOcr = false,
    this.explicitUserConsent = false,
    this.cloudVisionEndpoint,
    this.cloudVisionApiKey,
  });

  bool get canUseCloud =>
      enableCloudOcr &&
      explicitUserConsent &&
      (cloudVisionEndpoint?.isNotEmpty ?? false) &&
      (cloudVisionApiKey?.isNotEmpty ?? false);
}

abstract class OcrEngine {
  String get id;
  Future<OcrEngineOutput> recognize(
    String imagePath, {
    String psm = '6',
    String language = 'ara',
    double weight = 1.0,
    String? whitelist,
  });
}

class TesseractOcrEngine implements OcrEngine {
  @override
  String get id => 'tesseract';

  @override
  Future<OcrEngineOutput> recognize(
    String imagePath, {
    String psm = '6',
    String language = 'ara',
    double weight = 1.0,
    String? whitelist,
  }) async {
    if (!File(imagePath).existsSync()) {
      return OcrEngineOutput(
          engineId: '$id:$language:psm$psm', text: '', baseWeight: weight);
    }
    try {
      final Map<String, String> args = {'psm': psm};
      if (whitelist != null && whitelist.isNotEmpty) {
        args['tessedit_char_whitelist'] = whitelist;
      }
      final text = await FlutterTesseractOcr.extractText(
        imagePath,
        language: language,
        args: args,
      );
      debugPrint('OCR_RAW ($language psm $psm): $text');
      return OcrEngineOutput(
        engineId: '$id:$language:psm$psm',
        text: text,
        baseWeight: weight,
      );
    } catch (e) {
      debugPrint('Tesseract error ($language psm $psm): $e');
      return OcrEngineOutput(
          engineId: '$id:$language:psm$psm', text: '', baseWeight: weight);
    }
  }
}

class MlKitLatinOcrEngine implements OcrEngine {
  @override
  String get id => 'mlkit_latin';

  @override
  Future<OcrEngineOutput> recognize(
    String imagePath, {
    String psm = '6',
    String language = 'latin',
    double weight = 1.2,
    String? whitelist,
  }) async {
    if (!File(imagePath).existsSync()) {
      return OcrEngineOutput(engineId: id, text: '', baseWeight: weight);
    }
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognizedText =
          await textRecognizer.processImage(InputImage.fromFilePath(imagePath));
      debugPrint('OCR_MLKIT_RAW:\n${recognizedText.text}');
      return OcrEngineOutput(
        engineId: id,
        text: recognizedText.text,
        baseWeight: weight,
      );
    } catch (e) {
      debugPrint('ML Kit OCR error: $e');
      return OcrEngineOutput(engineId: id, text: '', baseWeight: weight);
    } finally {
      await textRecognizer.close();
    }
  }
}

/// Optional Cloud Vision provider (Google Cloud Vision `DOCUMENT_TEXT_DETECTION`).
/// Strictly enforces [explicitUserConsent] before any network upload.
class CloudVisionOcrEngine implements OcrEngine {
  final String endpoint;
  final String apiKey;
  final bool explicitUserConsent;

  const CloudVisionOcrEngine({
    required this.endpoint,
    required this.apiKey,
    required this.explicitUserConsent,
  });

  @override
  String get id => 'cloud_vision';

  @override
  Future<OcrEngineOutput> recognize(
    String imagePath, {
    String psm = '6',
    String language = 'ar',
    double weight = 2.0,
    String? whitelist,
  }) async {
    if (!explicitUserConsent || !File(imagePath).existsSync()) {
      return OcrEngineOutput(engineId: id, text: '', baseWeight: weight);
    }
    try {
      final bytes = await File(imagePath).readAsBytes();
      final payload = jsonEncode({
        'requests': [
          {
            'image': {'content': base64Encode(bytes)},
            'features': [
              {'type': 'DOCUMENT_TEXT_DETECTION'}
            ],
            'imageContext': {
              'languageHints': ['ar', 'en']
            }
          }
        ]
      });
      final uri = Uri.parse('$endpoint?key=$apiKey');
      final response = await http
          .post(uri,
              headers: {'Content-Type': 'application/json'}, body: payload)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final String text = decoded['responses']?[0]?['fullTextAnnotation']
                    ?['text']
                ?.toString() ??
            '';
        return OcrEngineOutput(engineId: id, text: text, baseWeight: weight);
      }
    } catch (e) {
      debugPrint('Cloud Vision OCR error: $e');
    }
    return OcrEngineOutput(engineId: id, text: '', baseWeight: weight);
  }
}
