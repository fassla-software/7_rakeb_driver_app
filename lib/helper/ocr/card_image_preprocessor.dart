import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

enum CardPreprocessVariant {
  clahe,
  sharpened,
  adaptive,
}

class PreprocessedCardImage {
  final CardPreprocessVariant variant;
  final img.Image image;

  const PreprocessedCardImage({
    required this.variant,
    required this.image,
  });
}

/// Modular image preprocessing pipeline for Egyptian National ID cards.
///
/// Handles EXIF orientation, card-region detection (margin removal),
/// specular glare suppression, tile-based CLAHE, denoising/sharpening,
/// and soft adaptive thresholding without destroying fine Arabic strokes.
class CardImagePreprocessor {
  /// Decodes and normalizes EXIF orientation, upscaling small images
  /// and capping oversized camera frames.
  static img.Image? decodeAndScale(List<int> bytes,
      {int minWidth = 1400, int maxWidth = 2400}) {
    final decoded = img.decodeImage(Uint8List.fromList(bytes));
    if (decoded == null) return null;
    img.Image oriented = img.bakeOrientation(decoded);
    final int targetWidth = oriented.width > maxWidth
        ? maxWidth
        : (oriented.width < minWidth ? minWidth : oriented.width);
    if (oriented.width != targetWidth) {
      oriented = img.copyResize(
        oriented,
        width: targetWidth,
        interpolation: img.Interpolation.cubic,
      );
    }
    return oriented;
  }

  /// Finds the light card on a dark table. A photo that is already filled
  /// by the card is returned unchanged.
  static img.Image detectCardRegion(img.Image src) {
    final int w = src.width;
    final int h = src.height;
    if (w < 120 || h < 80) return src;

    double lumAt(int x, int y) {
      final pixel = src.getPixel(x, y);
      return (pixel.r.toDouble() + pixel.g.toDouble() + pixel.b.toDouble()) / 3;
    }

    final List<double> rows = List<double>.filled(h, 0);
    int brightRows = 0;
    for (int y = 0; y < h; y++) {
      double sum = 0;
      int count = 0;
      for (int x = 0; x < w; x += 3) {
        sum += lumAt(x, y);
        count++;
      }
      rows[y] = sum / count;
      if (rows[y] > 140) brightRows++;
    }
    if (brightRows > h * 0.75) return src;

    final List<double> darkest = List<double>.from(rows)..sort();
    final int quarter = math.max(1, h ~/ 4);
    double bg = 0;
    for (int i = 0; i < quarter; i++) {
      bg += darkest[i];
    }
    bg /= quarter;
    final double thresh = bg + 45;

    int top = 0;
    while (top < h - 1 && rows[top] <= thresh) {
      top++;
    }
    int bottom = h - 1;
    while (bottom > top && rows[bottom] <= thresh) {
      bottom--;
    }
    if (bottom - top < h * 0.25) return src;

    final List<double> cols = List<double>.filled(w, 0);
    for (int x = 0; x < w; x++) {
      double sum = 0;
      int count = 0;
      for (int y = top; y <= bottom; y += 3) {
        sum += lumAt(x, y);
        count++;
      }
      cols[x] = count == 0 ? 0 : sum / count;
    }
    final List<double> darkCols = List<double>.from(cols)..sort();
    final int colQuarter = math.max(1, w ~/ 4);
    double colBg = 0;
    for (int i = 0; i < colQuarter; i++) {
      colBg += darkCols[i];
    }
    colBg /= colQuarter;
    final double colThresh = colBg + 40;

    int left = 0;
    while (left < w - 1 && cols[left] <= colThresh) {
      left++;
    }
    int right = w - 1;
    while (right > left && cols[right] <= colThresh) {
      right--;
    }
    if (right - left < w * 0.35) return src;

    final double fracW = (right - left + 1) / w;
    final double fracH = (bottom - top + 1) / h;
    if (fracW > 0.94 && fracH > 0.94) return src;

    final int padX = (w * 0.015).round();
    final int padY = (h * 0.015).round();
    final int cx = (left - padX).clamp(0, w - 1);
    final int cy = (top - padY).clamp(0, h - 1);
    final int cw = (right - left + 1 + padX * 2).clamp(1, w - cx);
    final int ch = (bottom - top + 1 + padY * 2).clamp(1, h - cy);
    return img.copyCrop(src, x: cx, y: cy, width: cw, height: ch);
  }

  /// Mitigates specular reflections/glare by soft-clamping extreme highlight
  /// spikes to the 92nd percentile luminance of the image.
  static img.Image suppressGlare(img.Image src) {
    final img.Image out = img.grayscale(img.Image.from(src));
    final List<int> hist = List<int>.filled(256, 0);
    final int total = out.width * out.height;
    if (total == 0) return out;

    for (final p in out) {
      hist[p.r.toInt().clamp(0, 255)]++;
    }
    final int targetCount = (total * 0.92).round();
    int acc = 0;
    int cap = 240;
    for (int i = 0; i < 256; i++) {
      acc += hist[i];
      if (acc >= targetCount) {
        cap = math.max(180, i);
        break;
      }
    }
    if (cap >= 250) return out;

    for (final p in out) {
      final int v = p.r.toInt();
      if (v > cap) {
        final int compressed = cap + ((v - cap) * 0.25).round();
        final int clamped = compressed.clamp(0, 255);
        p
          ..r = clamped
          ..g = clamped
          ..b = clamped;
      }
    }
    return out;
  }

  /// Contrast Limited Adaptive Histogram Equalization (CLAHE) on grayscale.
  /// Enhances local text/digit contrast against watermarks & uneven lighting
  /// without clipping global highlights/shadows.
  static img.Image applyClahe(
    img.Image src, {
    int gridX = 8,
    int gridY = 8,
    double clipLimit = 2.5,
  }) {
    final img.Image gray = img.grayscale(img.Image.from(src));
    final int w = gray.width;
    final int h = gray.height;
    if (w < gridX * 2 || h < gridY * 2) return gray;

    final int tileW = (w / gridX).ceil();
    final int tileH = (h / gridY).ceil();

    // Build per-tile clipped CDF lookup tables.
    final List<List<List<int>>> luts = List.generate(
      gridY,
      (_) => List.generate(gridX, (_) => List<int>.filled(256, 0)),
    );

    for (int ty = 0; ty < gridY; ty++) {
      final int y0 = ty * tileH;
      final int y1 = math.min(h, y0 + tileH);
      for (int tx = 0; tx < gridX; tx++) {
        final int x0 = tx * tileW;
        final int x1 = math.min(w, x0 + tileW);
        final int area = math.max(1, (x1 - x0) * (y1 - y0));
        final List<int> hist = List<int>.filled(256, 0);
        for (int y = y0; y < y1; y++) {
          for (int x = x0; x < x1; x++) {
            hist[gray.getPixel(x, y).r.toInt().clamp(0, 255)]++;
          }
        }

        // Clip histogram & redistribute excess uniformly.
        final int clip = math.max(1, (clipLimit * area / 256).round());
        int excess = 0;
        for (int i = 0; i < 256; i++) {
          if (hist[i] > clip) {
            excess += hist[i] - clip;
            hist[i] = clip;
          }
        }
        final int redist = excess ~/ 256;
        final int rem = excess % 256;
        for (int i = 0; i < 256; i++) {
          hist[i] += redist + (i < rem ? 1 : 0);
        }

        int cdf = 0;
        int cdfMin = -1;
        for (int i = 0; i < 256; i++) {
          cdf += hist[i];
          if (cdfMin < 0 && cdf > 0) cdfMin = cdf;
          final int denom = math.max(1, area - cdfMin);
          luts[ty][tx][i] = (((cdf - cdfMin) * 255) / denom).round().clamp(0, 255);
        }
      }
    }

    // Bilinear interpolation across tile centers.
    for (int y = 0; y < h; y++) {
      final double fy = ((y + 0.5) / tileH) - 0.5;
      final int ty0 = fy.floor().clamp(0, gridY - 1);
      final int ty1 = math.min(gridY - 1, ty0 + 1);
      final double wy = (fy - ty0).clamp(0.0, 1.0);

      for (int x = 0; x < w; x++) {
        final double fx = ((x + 0.5) / tileW) - 0.5;
        final int tx0 = fx.floor().clamp(0, gridX - 1);
        final int tx1 = math.min(gridX - 1, tx0 + 1);
        final double wx = (fx - tx0).clamp(0.0, 1.0);

        final p = gray.getPixel(x, y);
        final int v = p.r.toInt().clamp(0, 255);
        final double top = luts[ty0][tx0][v] * (1 - wx) + luts[ty0][tx1][v] * wx;
        final double bot = luts[ty1][tx0][v] * (1 - wx) + luts[ty1][tx1][v] * wx;
        final int outV = (top * (1 - wy) + bot * wy).round().clamp(0, 255);
        p
          ..r = outV
          ..g = outV
          ..b = outV;
      }
    }
    return gray;
  }

  /// Light denoising followed by unsharp-mask sharpening for blurry photos.
  static img.Image denoiseAndSharpen(img.Image src) {
    final img.Image denoised = img.gaussianBlur(img.Image.from(src), radius: 1);
    const List<num> sharpenKernel = [
      0, -0.5, 0,
      -0.5, 3, -0.5,
      0, -0.5, 0,
    ];
    return img.convolution(denoised, filter: sharpenKernel, div: 1, offset: 0);
  }

  /// Soft local-mean adaptive thresholding using an integral image.
  static img.Image adaptiveThreshold(
    img.Image src, {
    int radius = 15,
    int bias = 14,
  }) {
    final img.Image gray = img.grayscale(img.Image.from(src));
    final int w = gray.width;
    final int h = gray.height;
    if (w == 0 || h == 0) return gray;

    final List<int> integral = List<int>.filled((w + 1) * (h + 1), 0);
    for (int y = 0; y < h; y++) {
      int rowSum = 0;
      for (int x = 0; x < w; x++) {
        rowSum += gray.getPixel(x, y).r.toInt();
        integral[(y + 1) * (w + 1) + (x + 1)] =
            integral[y * (w + 1) + (x + 1)] + rowSum;
      }
    }

    for (int y = 0; y < h; y++) {
      final int y1 = (y - radius).clamp(0, h - 1);
      final int y2 = (y + radius).clamp(0, h - 1);
      for (int x = 0; x < w; x++) {
        final int x1 = (x - radius).clamp(0, w - 1);
        final int x2 = (x + radius).clamp(0, w - 1);
        final int count = (x2 - x1 + 1) * (y2 - y1 + 1);
        final int sum = integral[(y2 + 1) * (w + 1) + (x2 + 1)] -
            integral[y1 * (w + 1) + (x2 + 1)] -
            integral[(y2 + 1) * (w + 1) + x1] +
            integral[y1 * (w + 1) + x1];
        final int localMean = sum ~/ count;
        final pixel = gray.getPixel(x, y);
        final int v = pixel.r.toInt() < (localMean - bias) ? 0 : 255;
        pixel
          ..r = v
          ..g = v
          ..b = v;
      }
    }
    return gray;
  }

  /// Builds multiple complementary preprocessing variants for OCR fusion.
  static List<PreprocessedCardImage> buildVariants(img.Image src,
      {bool includeAdaptive = true}) {
    final img.Image glareFree = suppressGlare(src);
    final img.Image clahe = applyClahe(glareFree);
    final img.Image sharpened = denoiseAndSharpen(clahe);

    final List<PreprocessedCardImage> variants = [
      PreprocessedCardImage(variant: CardPreprocessVariant.clahe, image: clahe),
      PreprocessedCardImage(
          variant: CardPreprocessVariant.sharpened, image: sharpened),
    ];
    if (includeAdaptive) {
      variants.add(
        PreprocessedCardImage(
          variant: CardPreprocessVariant.adaptive,
          image: adaptiveThreshold(glareFree),
        ),
      );
    }
    return variants;
  }

}
