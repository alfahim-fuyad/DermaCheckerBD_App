/// Unit test for the on-device quality pipeline used by the Image Quality
/// Checker (photo guide) when the backend extension is unavailable.
///   flutter test test/local_quality_service_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:derma_checker_bd/services/local_quality_service.dart';

import 'package:flutter_test/flutter_test.dart';

Future<File> _writePng(String name, int w, int h,
    List<int> Function(int x, int y, int index) rgba) async {
  final data = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final c = rgba(x, y, i);
      data[i] = c[0];
      data[i + 1] = c[1];
      data[i + 2] = c[2];
      data[i + 3] = 255;
    }
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(data);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  frame.image.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  final file = File('${Directory.systemTemp.path}/$name.png')
    ..writeAsBytesSync(png!.buffer.asUint8List());
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sharp, well-lit skin-tone image passes and produces all checks',
      () async {
    // Noise texture over a skin tone base — high Laplacian variance
    // (sharp), mid luminance, visible skin pixels.
    final f = await _writePng('dq_good', 640, 480, (x, y, i) {
      final noise = ((x * 13 + y * 7) % 64) - 32;
      return [188 + noise, 138 + noise, 116 + noise];
    });

    final r = await LocalQualityService.check(f.path);
    expect(r.checks.length, 6, reason: 'all six checks present');
    expect(r.imageSize, [640, 480]);
    expect(r.overallScore, inInclusiveRange(0, 100));
    expect(r.suitable, isTrue,
        reason: 'sharp + well-lit + skin-tone image should pass '
            '(fails: ${[for (final c in r.checks) if (!c.passed) c.name]})');
    f.deleteSync();
  });

  test('flat blurry image fails the sharpness check', () async {
    // Perfectly uniform image — Laplacian variance is 0 → blur check
    // must fail even though brightness/exposure are ideal.
    final f = await _writePng('dq_blur', 640, 480, (x, y, i) => [160, 128, 110]);

    final r = await LocalQualityService.check(f.path);
    final blur = r.checks.firstWhere((c) => c.name == 'blur');
    expect(blur.passed, isFalse, reason: 'variance 0 must fail the gate');
    expect(r.suitable, isFalse,
        reason: 'blur is a hard gate — the report must not be suitable');
    f.deleteSync();
  });

  test('very dark image fails the brightness check', () async {
    final f = await _writePng('dq_dark', 640, 480, (x, y, i) {
      final noise = ((x * 11 + y * 5) % 20) - 10;
      return [18 + noise, 14 + noise, 12 + noise];
    });

    final r = await LocalQualityService.check(f.path);
    final brightness = r.checks.firstWhere((c) => c.name == 'brightness');
    expect(brightness.passed, isFalse, reason: 'mean luminance ~15 < 60');
    expect(r.suitable, isFalse);
    f.deleteSync();
  });
}
