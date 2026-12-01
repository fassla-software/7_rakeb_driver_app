import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image_picker/image_picker.dart';

class FaceCheckResult {
  final bool isValid;
  final String? errorKey;

  const FaceCheckResult({required this.isValid, this.errorKey});
}

class FaceDetectionHelper {
  static Future<FaceCheckResult> verifySelfie(XFile imageFile) async {
    final inputImage = InputImage.fromFilePath(imageFile.path);
    final options = FaceDetectorOptions(
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.15,
    );
    final faceDetector = FaceDetector(options: options);
    try {
      final List<Face> faces = await faceDetector.processImage(inputImage);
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
      return const FaceCheckResult(
        isValid: false,
        errorKey: 'selfie_no_face_detected',
      );
    } finally {
      await faceDetector.close();
    }
  }
}
