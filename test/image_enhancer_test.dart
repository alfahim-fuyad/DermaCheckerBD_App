/// Tests for ImageEnhancerService — the real brightness/contrast pixel
/// processing behind the Customize & Enhance section (website customizer
/// parity: brightness×b then contrast around 128, JPEG output ≤ upload
/// budget, original untouched, `-customized.jpg` naming).
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:derma_checker_bd/services/image_enhancer_service.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Builds an 8×8 JPEG with one solid colour (predictable pixels).
Uint8List _jpegOf(int r, int g, int b) {
  final im = img.Image(width: 8, height: 8);
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      im.setPixelRgba(x, y, r, g, b, 255);
    }
  }
  return img.JpegEncoder(quality: 95).encode(im);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('brightness 150% scales mid pixels up (CSS filter semantics)',
      () async {
    // Grey 100 → ×1.5 = 150.
    final src = _jpegOf(100, 100, 100);
    final out = await ImageEnhancerService.process(
      bytes: src,
      brightnessPercent: 150,
      contrastPercent: 100,
      fileNameStem: 'lesion',
    );
    final decoded =
        img.decodeJpg(out.jpegBytes)!;
    expect(decoded.getPixel(0, 0).r.round(), 150);
    expect(out.fileName, 'lesion-customized.jpg');
  });

  test('contrast 150% stretches around 128 and clamps', () async {
    // Grey 200 → (200−128)×1.5+128 = 236; grey 40 → (40−128)×1.5+128 = −4 → 0.
    final src = _jpegOf(200, 200, 200);
    final out = await ImageEnhancerService.process(
      bytes: src,
      brightnessPercent: 100,
      contrastPercent: 150,
      fileNameStem: 'x',
    );
    final decoded = img.decodeJpg(out.jpegBytes)!;
    final v = decoded.getPixel(0, 0).r.round();
    // JPEG is lossy — allow a small tolerance around 236.
    expect(v, inInclusiveRange(228, 244));

    final dark = _jpegOf(40, 40, 40);
    final outDark = await ImageEnhancerService.process(
      bytes: dark,
      brightnessPercent: 100,
      contrastPercent: 150,
      fileNameStem: 'x',
    );
    final decodedDark = img.decodeJpg(outDark.jpegBytes)!;
    expect(decodedDark.getPixel(0, 0).r.round(), lessThanOrEqualTo(6));
  });

  test('brightness+contrast compose in the website\'s order', () async {
    // CSS order: brightness first, then contrast.
    // 100 → ×1.2 = 120 → (120−128)×1.5+128 = 116.
    final src = _jpegOf(100, 100, 100);
    final out = await ImageEnhancerService.process(
      bytes: src,
      brightnessPercent: 120,
      contrastPercent: 150,
      fileNameStem: 'x',
    );
    final decoded = img.decodeJpg(out.jpegBytes)!;
    final v = decoded.getPixel(0, 0).r.round();
    expect(v, inInclusiveRange(108, 124));
  });

  test('stats reflect the enhancement (mean moves up with brightness)',
      () async {
    final src = _jpegOf(90, 90, 90);
    final before = await ImageEnhancerService.stats(src);
    expect(before.meanLuminance, closeTo(90, 6));

    final out = await ImageEnhancerService.process(
      bytes: src,
      brightnessPercent: 160,
      contrastPercent: 100,
      fileNameStem: 'x',
    );
    expect(out.stats.meanLuminance, greaterThan(before.meanLuminance + 30));
    expect(out.stats.width, 8);
    expect(out.stats.height, 8);
    expect(out.jpegBytes.length, lessThan(64 * 1024));
  });

  test('output stays within the upload budget guard', () async {
    // A noisy 512×512 image compresses poorly; the quality ladder must
    // keep the JPEG under the 10 MB − 64 KB budget.
    final im = img.Image(width: 512, height: 512);
    var seed = 7;
    int rnd() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed >> 16;
    }

    for (var y = 0; y < 512; y++) {
      for (var x = 0; x < 512; x++) {
        im.setPixelRgba(x, y, rnd() % 256, rnd() % 256, rnd() % 256, 255);
      }
    }
    final noisy = img.JpegEncoder(quality: 100).encode(im);
    final out = await ImageEnhancerService.process(
      bytes: noisy,
      brightnessPercent: 130,
      contrastPercent: 120,
      fileNameStem: 'noisy',
    );
    expect(out.jpegBytes.length, lessThanOrEqualTo(10 * 1024 * 1024));
    expect(out.jpegQuality, 92,
        reason:
            'a small image fits the budget at full quality — no needless '
            'step-down (the ladder only kicks in for large photos)');
  });

  test('dart:ui decode path works on test-boundary JPEGs', () async {
    // Sanity: the same decode path used by stats()/process() decodes a
    // real encoded image inside the flutter tester.
    final buffer =
        await ui.ImmutableBuffer.fromUint8List(_jpegOf(10, 20, 30));
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    expect(descriptor.width, 8);
    expect(descriptor.height, 8);
    buffer.dispose();
  });
}
