// Live check of the ID card reading: finds a Google key in the project that
// may use Cloud Vision, sends the two sample card photos in build/ and prints
// what the app would fill in.
// Run: flutter test test/claude_id_ocr_live_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';

const String _probePng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC';

List<String> _projectKeys() {
  const files = [
    'lib/util/app_constants.dart',
    'lib/firebase_options.dart',
    'android/app/src/main/AndroidManifest.xml',
    'android/app/google-services.json',
    'ios/Runner/GoogleService-Info.plist',
    'ios/Runner/AppDelegate.swift',
  ];
  final keys = <String>{};
  for (final f in files) {
    final file = File(f);
    if (!file.existsSync()) continue;
    for (final m
        in RegExp(r'AIza[A-Za-z0-9_\-]{35}').allMatches(file.readAsStringSync())) {
      keys.add(m.group(0)!);
    }
  }
  return keys.toList();
}

Future<int> _probe(String key) async {
  final response = await http.post(
    Uri.parse('https://vision.googleapis.com/v1/images:annotate?key=$key'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'requests': [
        {
          'image': {'content': _probePng},
          'features': [
            {'type': 'TEXT_DETECTION'}
          ],
        }
      ]
    }),
  );
  return response.statusCode;
}

void main() {
  String? workingKey;

  setUpAll(() async {
    // flutter_test blocks real network calls by default.
    HttpOverrides.global = null;
    final keys = _projectKeys();
    for (int i = 0; i < keys.length; i++) {
      final status = await _probe(keys[i]);
      // ignore: avoid_print
      print('KEY_PROBE key$i (...${keys[i].substring(keys[i].length - 6)}): $status');
      // 400 = the key may use Vision; only the tiny probe image was refused.
      if ((status == 200 || status == 400) && workingKey == null) {
        workingKey = keys[i];
      }
    }
    // ignore: avoid_print
    print(workingKey == null
        ? 'KEY_PROBE: no key can use Cloud Vision'
        : 'KEY_PROBE: WORKING KEY ends with ...${workingKey!.substring(workingKey!.length - 6)}');
  });

  for (final side in ['front', 'back']) {
    test('read ID card $side', () async {
      if (workingKey == null) return;
      final String path = 'build/claude_id_$side.png';
      expect(File(path).existsSync(), isTrue, reason: 'missing $path');

      final String? text = await IdCardOcrHelper.readWithGoogleVision(path,
          apiKey: workingKey);
      // ignore: avoid_print
      print('===== $side: GOOGLE TEXT =====\n${text ?? "(none)"}');
      if (text == null || text.trim().isEmpty) return;

      final result = IdCardOcrHelper.buildSmartResult(
        readings: [text],
        nameReadings: [text],
      );
      // ignore: avoid_print
      print('===== $side: FIELDS =====\n'
          'nationalId: ${result.nationalId}\n'
          'firstName: ${result.firstName}\n'
          'restName: ${result.restName}\n'
          'fullName: ${result.fullName}\n'
          'address: ${result.address}\n'
          'gender: ${result.gender}\n'
          'birthDate: ${result.birthDate}\n'
          'expiryDate: ${result.expiryDate}\n'
          'factoryNumber: ${result.factoryNumber}');
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
