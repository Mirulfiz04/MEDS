import 'dart:math' as math;
import 'dart:ui' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as imglib;
import 'package:meds_flutter_no_python/services/face_crop.dart';

/// 200x200 grey image with two white "eyes" 60 px apart, the pair turned
/// [ccwDeg] counter-clockwise as displayed (the right eye rises).
imglib.Image _eyes(double ccwDeg) {
  final img = imglib.Image(width: 200, height: 200, numChannels: 3);
  imglib.fill(img, color: imglib.ColorRgb8(90, 90, 90));
  final rad = ccwDeg * math.pi / 180;
  for (final s in [-1, 1]) {
    imglib.fillCircle(img,
        x: (100 + s * 30 * math.cos(rad)).round(),
        y: (100 - s * 30 * math.sin(rad)).round(),
        radius: 5,
        color: imglib.ColorRgb8(255, 255, 255));
  }
  return img;
}

/// Mean y of the bright pixels in the left / right half of [img].
(double, double) _eyeY(imglib.Image img) {
  double mean(int from, int to) {
    var sum = 0, n = 0;
    for (var y = 0; y < img.height; y++) {
      for (var x = from; x < to; x++) {
        if (img.getPixel(x, y).r > 200) {
          sum += y;
          n++;
        }
      }
    }
    return n == 0 ? double.nan : sum / n;
  }

  return (mean(0, img.width ~/ 2), mean(img.width ~/ 2, img.width));
}

void main() {
  const box = Rect.fromLTWH(50, 50, 100, 100);

  test('a rolled face is turned so the eyes are level', () {
    final tilted = _eyes(20);
    final (l0, r0) = _eyeY(cropFace(tilted, box, margin: 1.4)!);
    expect((l0 - r0).abs(), greaterThan(15)); // plain crop stays tilted

    final (l, r) = _eyeY(cropFace(tilted, box, margin: 1.4, rollDeg: 20)!);
    expect((l - r).abs(), lessThan(2));
  });

  test('the roll read from the eye positions levels the face', () {
    for (final ccw in [20.0, -20.0]) {
      final rad = ccw * math.pi / 180;
      math.Point<int> eye(int s) => math.Point(
          (100 + s * 30 * math.cos(rad)).round(),
          (100 - s * 30 * math.sin(rad)).round());
      for (final roll in [eyeRoll(eye(-1), eye(1)), eyeRoll(eye(1), eye(-1))]) {
        expect(roll, closeTo(ccw, 2));
        final (l, r) =
            _eyeY(cropFace(_eyes(ccw), box, margin: 1.4, rollDeg: roll)!);
        expect((l - r).abs(), lessThan(3));
      }
    }
    expect(eyeRoll(null, const math.Point(1, 1)), isNull);
  });

  test('a small or missing roll gives the plain crop', () {
    final img = _eyes(0);
    final plain = cropFace(img, box, margin: 1.4)!;
    for (final roll in [null, 2.0, -2.9]) {
      final c = cropFace(img, box, margin: 1.4, rollDeg: roll)!;
      expect((c.width, c.height), (plain.width, plain.height));
    }
  });

  test('the rotated crop keeps the plain crop size, also at the image edge', () {
    final img = _eyes(0);
    const edge = Rect.fromLTWH(0, 0, 60, 60);
    final plain = cropFace(img, edge, margin: 1.4)!;
    final rolled = cropFace(img, edge, margin: 1.4, rollDeg: 15)!;
    expect((rolled.width, rolled.height), (plain.width, plain.height));
  });

  test('the model input is resized bilinearly, not nearest', () {
    final img = imglib.Image(width: 2, height: 2, numChannels: 3);
    for (var y = 0; y < 2; y++) {
      img.setPixelRgb(1, y, 255, 255, 255); // black column, white column
    }
    final out = resizeFace(img, 8);
    expect((out.width, out.height), (8, 8));
    expect(out.any((p) => p.r > 0 && p.r < 255), isTrue);
  });

  test('a crop under 8 px is rejected', () {
    expect(cropFace(_eyes(0), const Rect.fromLTWH(10, 10, 4, 4), margin: 1.4),
        isNull);
  });
}
