import 'package:ride_sharing_user_app/helper/ocr/egyptian_id_field_extractor.dart';
import 'package:ride_sharing_user_app/helper/ocr/ocr_engine.dart';

class FusedFieldCandidate<T> {
  final T? value;
  final double confidence;
  final int votes;

  const FusedFieldCandidate({
    required this.value,
    required this.confidence,
    required this.votes,
  });
}

/// Fuses OCR outputs from multiple engines and preprocessing variants using
/// weighted voting and Egyptian National ID domain validation.
///
/// Never fabricates missing data: fields without a valid, confident candidate
/// remain null.
class OcrResultFusion {
  static FusedFieldCandidate<String> fuseNationalId(
    List<OcrEngineOutput> outputs, {
    DateTime? now,
  }) {
    final Map<String, double> scores = {};
    final Map<String, int> counts = {};
    double totalWeight = 0;

    for (final output in outputs) {
      if (!output.isNotEmpty) continue;
      totalWeight += output.baseWeight;
      for (final id in EgyptianIdFieldExtractor.exactNationalIds(
          output.text, now: now)) {
        final double govBonus =
            EgyptianIdFieldExtractor.governorateCodes.contains(id.substring(7, 9))
                ? 0.25
                : 0.0;
        scores[id] = (scores[id] ?? 0) + output.baseWeight + govBonus;
        counts[id] = (counts[id] ?? 0) + 1;
      }
    }

    if (scores.isEmpty) {
      return const FusedFieldCandidate(value: null, confidence: 0, votes: 0);
    }

    final bestEntry =
        scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final int bestVotes = counts[bestEntry.key] ?? 1;
    final double conf = totalWeight <= 0
        ? 0.5
        : (bestEntry.value / (totalWeight * 0.5)).clamp(0.35, 1.0);
    return FusedFieldCandidate(
      value: bestEntry.key,
      confidence: conf,
      votes: bestVotes,
    );
  }

  static FusedFieldCandidate<String> fuseFactoryNumber(
    List<OcrEngineOutput> outputs,
  ) {
    final Map<String, double> scores = {};
    final Map<String, int> counts = {};

    for (final output in outputs) {
      if (!output.isNotEmpty) continue;
      final normalized = EgyptianIdFieldExtractor.normalizeDigits(output.text);
      for (final serial
          in EgyptianIdFieldExtractor.extractSerialNumbers(normalized)) {
        // Egyptian ID factory numbers are usually 2 letters + 7 digits (e.g. LO2579572).
        final double formatBonus =
            RegExp(r'^[A-Z]{2}\d{7}$').hasMatch(serial) ? 0.5 : 0.0;
        scores[serial] =
            (scores[serial] ?? 0) + output.baseWeight + formatBonus;
        counts[serial] = (counts[serial] ?? 0) + 1;
      }
    }

    if (scores.isEmpty) {
      return const FusedFieldCandidate(value: null, confidence: 0, votes: 0);
    }

    final bestEntry =
        scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final int votes = counts[bestEntry.key] ?? 1;
    final double conf =
        (0.45 + (votes * 0.2) + (RegExp(r'^[A-Z]{2}\d{7}$').hasMatch(bestEntry.key) ? 0.25 : 0.0))
            .clamp(0.0, 1.0);
    return FusedFieldCandidate(
      value: bestEntry.key,
      confidence: conf,
      votes: votes,
    );
  }
}
