/// ImageEnhancerService — the app-side twin of the website's "Customize
/// Image" customizer (the /quality/ page canvas pipeline).
///
/// The website renders `brightness(X%) contrast(Y%)` into a canvas and
/// bakes the filtered pixels into the exported JPEG (≤10 MB), which is
/// what gets downloaded and submitted for prediction. This service does
/// the same real pixel processing on-device:
///
///   - brightness:  v' = v × (percent / 100)
///   - contrast:    v' = (v − 128) × (percent / 100) + 128
///   applied in that order, per channel, via a 256-entry LUT.
///
/// The ORIGINAL image is never mutated — every call decodes fresh and the
/// enhanced result is a new JPEG (quality stepped 92 → 60 until it fits
/// the backend's 10 MB limit, minus multipart overhead headroom, exactly
/// like the website's `dataUrlBytes` guard).
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../core/config/app_config.dart';

/// Before/after image statistics (computed on identical pixel sets).
class ImageStats {
  const ImageStats({
    required this.width,
    required this.height,
    required this.byteSize,
    required this.meanLuminance,
    required this.luminanceStd,
    required this.clippingRatio,
  });

  final int width;
  final int height;
  final int byteSize;

  /// Mean luminance 0-255 (the quality check's brightness metric).
  final double meanLuminance;

  /// Luminance standard deviation — a real contrast measure.
  final double luminanceStd;

  /// Fraction of pixels fully clipped (<15 / >240) — the exposure metric.
  final double clippingRatio;

  String get resolutionLabel => '$width×$height';

  String get brightnessLabel =>
      '${(meanLuminance / 255 * 100).round()}%';

  String get contrastLabel => luminanceStd.toStringAsFixed(1);

  String get clippingLabel => '${(clippingRatio * 100).toStringAsFixed(1)}%';

  String get sizeLabel => '${(byteSize / 1024).round()} KB';
}

/// One processed result (the enhanced JPEG + its stats).
class EnhancedImage {
  const EnhancedImage({
    required this.jpegBytes,
    required this.stats,
    required this.fileName,
    required this.jpegQuality,
  });

  final Uint8List jpegBytes;
  final ImageStats stats;
  final String fileName;

  /// Actual JPEG quality used after the size-fitting step-down.
  final int jpegQuality;

  bool get exceedsUploadLimit => jpegBytes.length > AppConfig.maxUploadBytes;
}

class ImageEnhancerService {
  ImageEnhancerService._();

  /// Multipart headroom before the backend's limit (the website keeps
  /// 64 KB of slack under 10 MB for the same reason).
  static const int _byteBudget = AppConfig.maxUploadBytes - 64 * 1024;

  /// JPEG quality ladder for the size-fitting step-down.
  static const List<int> _qualityLadder = [92, 88, 82, 75, 68, 60];

  /// Decodes pixels for processing at [maxWidth] on the long side
  /// (aspect preserved) using dart:ui's fast native codecs.
  static Future<({Uint8List rgba, int width, int height})> _decode(
    Uint8List bytes,
    int maxWidth,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final targetWidth = math.min(maxWidth, descriptor.width);
    final codec = await descriptor.instantiateCodec(targetWidth: targetWidth);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    final w = frame.image.width;
    final h = frame.image.height;
    frame.image.dispose();
    codec.dispose();
    buffer.dispose();
    if (data == null) {
      throw const FormatException('Could not read image pixels.');
    }
    return (rgba: data.buffer.asUint8List(), width: w, height: h);
  }

  /// Computes statistics for an encoded image (analysis copy at ≤640 px,
  /// mirroring the quality check's analysis scale).
  static Future<ImageStats> stats(Uint8List bytes) async {
    final decoded = await _decode(bytes, 640);
    final s = _statsFromRgba(decoded.rgba);
    return ImageStats(
      width: decoded.width,
      height: decoded.height,
      byteSize: bytes.length,
      meanLuminance: s.$1,
      luminanceStd: s.$2,
      clippingRatio: s.$3,
    );
  }

  /// (mean luminance, std, clipping ratio) over an RGBA buffer.
  static (double, double, double) _statsFromRgba(Uint8List rgba) {
    final n = rgba.length ~/ 4;
    double sum = 0;
    double sumSq = 0;
    var clipped = 0;
    for (var i = 0; i < rgba.length; i += 4) {
      final l = (0.299 * rgba[i] +
              0.587 * rgba[i + 1] +
              0.114 * rgba[i + 2])
          .clamp(0, 255);
      sum += l;
      sumSq += l * l;
      if (l < 15 || l > 240) clipped++;
    }
    final mean = sum / n;
    final std = math.sqrt(math.max(0, sumSq / n - mean * mean));
    return (mean, std, clipped / n);
  }

  /// Applies the brightness/contrast LUT to an RGBA buffer IN PLACE.
  static void _applyAdjustments(
    Uint8List rgba,
    double brightnessPercent,
    double contrastPercent,
  ) {
    final b = brightnessPercent / 100.0;
    final c = contrastPercent / 100.0;
    final lut = Uint8List(256);
    for (var v = 0; v < 256; v++) {
      final adjusted = (v * b - 128) * c + 128;
      lut[v] = adjusted.round().clamp(0, 255);
    }
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = lut[rgba[i]];
      rgba[i + 1] = lut[rgba[i + 1]];
      rgba[i + 2] = lut[rgba[i + 2]];
    }
  }

  /// Runs the REAL processing pipeline (decode → LUT → JPEG encode →
  /// size fit) and returns the enhanced image with its post stats.
  ///
  /// [maxWidth] caps the output resolution (the Scan flow already caps
  /// uploads at 2200 px, so the default matches the real upload path).
  static Future<EnhancedImage> process({
    required Uint8List bytes,
    required double brightnessPercent,
    required double contrastPercent,
    required String fileNameStem,
    int maxWidth = 2200,
  }) async {
    final decoded = await _decode(bytes, maxWidth);
    final rgba = decoded.rgba;
    final w = decoded.width;
    final h = decoded.height;

    _applyAdjustments(rgba, brightnessPercent, contrastPercent);

    // Post-adjustment stats on the SAME pixels that get encoded.
    final post = _statsFromRgba(rgba);

    // Encode JPEG, stepping quality down until it fits the upload budget.
    Uint8List out = Uint8List(0);
    var quality = _qualityLadder.first;
    final rgbaImage = img.Image.fromBytes(
      width: w,
      height: h,
      bytes: rgba.buffer,
      numChannels: 4,
    );
    for (final q in _qualityLadder) {
      quality = q;
      out = img.JpegEncoder(quality: q).encode(rgbaImage);
      if (out.length <= _byteBudget) break;
    }

    final safeStem = fileNameStem.isEmpty ? 'skin-image' : fileNameStem;
    return EnhancedImage(
      jpegBytes: out,
      stats: ImageStats(
        width: w,
        height: h,
        byteSize: out.length,
        meanLuminance: post.$1,
        luminanceStd: post.$2,
        clippingRatio: post.$3,
      ),
      fileName: '$safeStem-customized.jpg',
      jpegQuality: quality,
    );
  }

  /// Operations the user can actually fix here, vs the ones that need a
  /// better photo (honest guidance — enhancement is not a sharpness tool).
  static const List<(String, String, bool)> operations = [
    ('Brightness normalization', 'Adjustable with the slider', true),
    ('Contrast normalization', 'Adjustable with the slider', true),
    ('Exposure (clipping)', 'Often improves with brightness/contrast', true),
    ('Resolution', 'Cannot be increased — re-shoot for more detail', false),
    ('Sharpness / blur', 'Cannot be fixed — hold steady and refocus', false),
  ];
}
