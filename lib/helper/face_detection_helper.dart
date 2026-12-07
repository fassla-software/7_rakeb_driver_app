import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class FaceCheckResult {
  final bool isValid;
  final String? errorKey;

  const FaceCheckResult({required this.isValid, this.errorKey});
}

class FaceDetectionHelper {
  static Future<FaceCheckResult> verifySelfie(XFile imageFile) async {
    final String preparedPath = await _uprightImagePath(imageFile.path);
    try {
      FaceCheckResult? result = await _detect(preparedPath);
      result ??= await _detect(preparedPath);
      return result ??
          const FaceCheckResult(
            isValid: false,
            errorKey: 'selfie_no_face_detected',
          );
    } finally {
      if (preparedPath != imageFile.path) {
        try {
          await File(preparedPath).delete();
        } catch (_) {}
      }
    }
  }

  /// Camera photos are often stored sideways. ML Kit misses the face unless
  /// the pixels themselves are upright.
  static Future<String> _uprightImagePath(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return path;
      final img.Image upright = img.bakeOrientation(decoded);
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/selfie_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(outPath).writeAsBytes(img.encodeJpg(upright, quality: 90));
      return outPath;
    } catch (e) {
      debugPrint('Selfie prepare error: $e');
      return path;
    }
  }

  static Future<FaceCheckResult?> _detect(String path) async {
    final faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast,
        minFaceSize: 0.12,
      ),
    );
    try {
      final List<Face> faces =
          await faceDetector.processImage(InputImage.fromFilePath(path));
      if (faces.isEmpty) {
        return const FaceCheckResult(
          isValid: false,
          errorKey: 'selfie_no_face_detected',
        );
      }
      if (faces.length > 1) {
        return const FaceCheckResult(
          isValid: false,
          errorKey: 'selfie_multiple_faces',
        );
      }
      return const FaceCheckResult(isValid: true);
    } catch (e) {
      debugPrint('Face detection error: $e');
      return null;
    } finally {
      await faceDetector.close();
    }
  }
}
