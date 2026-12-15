/// On-device fallback for the Smart Photo Guide quality check.
///
/// The backend extension (`POST /api/ext/quality/check/`, reusing the
/// website's ImageQualityService) is the primary path. When the extension
/// is not deployed (404 on the live host), this service runs the SAME
/// heuristic checks locally on the device so the guide still produces a
/// real report — never fake values:
///
///   resolution · sharpness/blur (Laplacian variance) · brightness (mean
///   luminance) · exposure (shadow/highlight clipping) · aspect/framing ·
///   skin plausibility (skin-tone pixel ratio).
///
/// Pure `dart:ui` — no extra packages. The image is decoded once at up to
/// 640 px on the long side for analysis; original dimensions come from the
/// image descriptor without materialising full-res pixels.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../models/prediction_models.dart';

class LocalQualityService {
  LocalQualityService._();

  /// Analysis copy is decoded at this width (aspect preserved).
  static const int _analysisWidth = 640;

  /// Laplacian-variance threshold calibrated for the 640 px analysis copy.
  /// Blurry captures typically land well below this; sharp ones far above.
  static const double _sharpnessThreshold = 150;

  /// Accepted mean-luminance range (0-255).
  static const double _brightnessMin = 60;
  static const double _brightnessMax = 200;

  /// Fraction of pixels fully clipped (<15 / >240) that is tolerated.
  static const double _clippingLimit = 0.08;

  /// Accepted width/height ratio bounds (portrait ↔ landscape).
  static const double _aspectMin = 0.45;
  static const double _aspectMax = 2.2;

  /// Minimum fraction of skin-tone pixels expected in a lesion photo.
  static const double _skinRatioMin = 0.05;

  /// Runs all checks on [filePath] and returns a report in the same shape
  /// the backend extension returns (QualityReport model).
  static Future<QualityReport> check(String filePath) async {
    final bytes = await File(filePath).readAsBytes();
    return checkBytes(bytes);
  }

  /// The same checks over already-loaded bytes — used by the Customize &
  /// Enhance section to honestly re-check the enhanced image.
  static Future<QualityReport> checkBytes(Uint8List bytes) async {

    // Read the ORIGINAL dimensions without decoding full-res pixels.
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final origW = descriptor.width;
    final origH = descriptor.height;

    // Analysis copy (downsampled, aspect preserved).
    final targetWidth = math.min(_analysisWidth, origW);
    final codec = await descriptor.instantiateCodec(
      targetWidth: targetWidth,
    );
    final frame = await codec.getNextFrame();
    final aw = frame.image.width;
    final ah = frame.image.height;
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    buffer.dispose();
    if (data == null) {
      throw const FormatException('Could not read image pixels.');
    }

    final rgba = data.buffer.asUint8List();
    final lum = Uint8List(aw * ah);
    var clipped = 0;
    var skin = 0;
    double sum = 0;
    for (var i = 0, p = 0; i < rgba.length; i += 4, p++) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final l = (0.299 * r + 0.587 * g + 0.114 * b)
          .round()
          .clamp(0, 255)
          .toInt();
      lum[p] = l;
      sum += l;
      if (l < 15 || l > 240) clipped++;
      // Classic RGB skin-tone rule (Heusch et al.).
      final maxC = math.max(r, math.max(g, b));
      final minC = math.min(r, math.min(g, b));
      if (r > 95 &&
          g > 40 &&
          b > 20 &&
          maxC - minC > 15 &&
          (r - g).abs() > 15 &&
          r > g &&
          r > b) {
        skin++;
      }
    }
    final pixelCount = aw * ah;
    final meanLum = sum / pixelCount;
    final clipping = clipped / pixelCount;
    final skinRatio = skin / pixelCount;

    // Laplacian variance (4-neighbour kernel) over the luminance map.
    double lapSum = 0;
    double lapSumSq = 0;
    var lapN = 0;
    for (var y = 1; y < ah - 1; y++) {
      final row = y * aw;
      for (var x = 1; x < aw - 1; x++) {
        final c = lum[row + x] * 4.0;
        final v = c -
            lum[row + x - 1] -
            lum[row + x + 1] -
            lum[row - aw + x] -
            lum[row + aw + x];
        lapSum += v;
        lapSumSq += v * v;
        lapN++;
      }
    }
    final lapMean = lapSum / lapN;
    final lapVar = lapSumSq / lapN - lapMean * lapMean;

    // ---- Checks (labels match the backend check set). ----
    final checks = <QualityCheck>[
      QualityCheck(
        name: 'resolution',
        label: 'Resolution',
        passed: math.min(origW, origH) >= 320,
        value: '$origW×$origH',
        message: math.min(origW, origH) >= 320
            ? 'Resolution is sufficient for analysis.'
            : 'Resolution is too low for a reliable check.',
        suggestion: math.min(origW, origH) >= 320
            ? ''
            : 'Use an original camera photo instead of a screenshot or heavily compressed thumbnail.',
      ),
      QualityCheck(
        name: 'blur',
        label: 'Sharpness / blur (Laplacian variance)',
        passed: lapVar >= _sharpnessThreshold,
        value: lapVar.toStringAsFixed(0),
        message: lapVar >= _sharpnessThreshold
            ? 'Image looks sharp.'
            : 'Image looks blurry.',
        suggestion: lapVar >= _sharpnessThreshold
            ? ''
            : 'Hold the phone steady and tap to focus before capturing.',
      ),
      QualityCheck(
        name: 'brightness',
        label: 'Brightness (mean luminance)',
        passed: meanLum >= _brightnessMin && meanLum <= _brightnessMax,
        value: (meanLum / 255).toStringAsFixed(2),
        message: meanLum >= _brightnessMin && meanLum <= _brightnessMax
            ? 'Exposure is balanced.'
            : meanLum < _brightnessMin
                ? 'Image is too dark.'
                : 'Image is too bright.',
        suggestion: meanLum >= _brightnessMin && meanLum <= _brightnessMax
            ? ''
            : 'Use indirect daylight; avoid strong shadows and the direct flash.',
      ),
      QualityCheck(
        name: 'exposure',
        label: 'Exposure (clipping in shadows / highlights)',
        passed: clipping <= _clippingLimit,
        value: '${(clipping * 100).toStringAsFixed(1)}%',
        message: clipping <= _clippingLimit
            ? 'Very few pixels are fully black or white.'
            : 'Too many pixels are fully black or white.',
        suggestion: clipping <= _clippingLimit
            ? ''
            : 'Avoid harsh direct light and deep shadows on the skin.',
      ),
      QualityCheck(
        name: 'aspect',
        label: 'Aspect ratio & framing',
        passed: origW / origH >= _aspectMin && origW / origH <= _aspectMax,
        value: (origW / origH).toStringAsFixed(2),
        message:
            origW / origH >= _aspectMin && origW / origH <= _aspectMax
                ? 'Framing looks natural.'
                : 'Framing is very elongated.',
        suggestion: origW / origH >= _aspectMin && origW / origH <= _aspectMax
            ? ''
            : 'Fill the frame with the lesion and its surroundings; avoid extreme crops.',
      ),
      QualityCheck(
        name: 'skin_plausibility',
        label: 'Skin plausibility (skin-tone pixel ratio)',
        passed: skinRatio >= _skinRatioMin,
        value: '${(skinRatio * 100).toStringAsFixed(1)}%',
        message: skinRatio >= _skinRatioMin
            ? 'Skin tones detected in the frame.'
            : 'No meaningful skin tones found.',
        suggestion: skinRatio >= _skinRatioMin
            ? ''
            : 'Make sure the photo shows the affected skin area clearly.',
      ),
    ];

    final passedCount = checks.where((c) => c.passed).length;
    // Same intent as the backend heuristic: blur and resolution are hard
    // gates; at most one of the remaining checks may fail.
    final suitable = passedCount >= 5 &&
        checks.firstWhere((c) => c.name == 'blur').passed &&
        checks.firstWhere((c) => c.name == 'resolution').passed;
    final suggestions = <String>[
      for (final c in checks)
        if (!c.passed && c.suggestion.isNotEmpty) c.suggestion,
    ];

    return QualityReport(
      overallScore: passedCount / checks.length * 100,
      suitable: suitable,
      checks: checks,
      suggestions: suggestions,
      imageSize: [origW, origH],
    );
  }
}
