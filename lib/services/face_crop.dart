import 'dart:math' as math;
import 'dart:ui' show Rect;
import 'package:image/image.dart' as imglib;

/// Rolls smaller than this (degrees) are left alone: the rotation would cost
/// more in blur than it gains in alignment.
const double _minRollDeg = 3;

/// Extra room around the crop so the rotation has real pixels at the corners.
const double _rotationPad = 1.4;

/// [face] stretched to the model's [size] x [size] input. Bilinear like the
/// training pipeline; the `image` package defaults to nearest.
imglib.Image resizeFace(imglib.Image face, int size) => imglib.copyResize(face,
    width: size, height: size, interpolation: imglib.Interpolation.linear);

/// Crops a square, padded by [margin], around the face [box] of [small].
/// With [rollDeg] (ML Kit `headEulerAngleZ`, positive = face turned
/// counter-clockwise as displayed) the crop is rotated so the eyes are level,
/// like the training images. The size and position relative to the face are the
/// same as for the plain crop. Returns null if the crop is under 8 px.
///
/// shortcut: the rotation sign follows ML Kit's documented convention and is
/// not yet checked on a device; flip the sign of [rollDeg] below if saved
/// crops come out tilted twice as much.
imglib.Image? cropFace(
  imglib.Image small,
  Rect box, {
  required double margin,
  double? rollDeg,
}) {
  final cx = box.left + box.width / 2;
  final cy = box.top + box.height / 2;
  final side = math.max(box.width, box.height) * margin;
  final x0 = (cx - side / 2).round().clamp(0, small.width - 1);
  final y0 = (cy - side / 2).round().clamp(0, small.height - 1);
  final x1 = (cx + side / 2).round().clamp(x0 + 1, small.width);
  final y1 = (cy + side / 2).round().clamp(y0 + 1, small.height);
  final w = x1 - x0;
  final h = y1 - y0;
  if (w < 8 || h < 8) return null;

  final plain = imglib.copyCrop(small, x: x0, y: y0, width: w, height: h);
  if (rollDeg == null || rollDeg.abs() < _minRollDeg) return plain;

  // A larger square around the face, turned clockwise by the roll.
  final big = side * _rotationPad;
  final bx0 = (cx - big / 2).round().clamp(0, small.width - 1);
  final by0 = (cy - big / 2).round().clamp(0, small.height - 1);
  final bx1 = (cx + big / 2).round().clamp(bx0 + 1, small.width);
  final by1 = (cy + big / 2).round().clamp(by0 + 1, small.height);
  final region = imglib.copyCrop(small,
      x: bx0, y: by0, width: bx1 - bx0, height: by1 - by0);
  final rotated = imglib.copyRotate(region,
      angle: rollDeg, interpolation: imglib.Interpolation.linear);

  // Where the face centre went (copyRotate turns clockwise about the centre),
  // then cut the same window around it that the plain crop used.
  final rad = rollDeg * math.pi / 180;
  final dx = cx - bx0 - region.width / 2;
  final dy = cy - by0 - region.height / 2;
  final fx = rotated.width / 2 + dx * math.cos(rad) - dy * math.sin(rad);
  final fy = rotated.height / 2 + dx * math.sin(rad) + dy * math.cos(rad);
  final cw = math.min(w, rotated.width);
  final ch = math.min(h, rotated.height);
  final wx = (fx + (x0 + w / 2 - cx) - cw / 2)
      .round()
      .clamp(0, rotated.width - cw);
  final wy = (fy + (y0 + h / 2 - cy) - ch / 2)
      .round()
      .clamp(0, rotated.height - ch);
  return imglib.copyCrop(rotated, x: wx, y: wy, width: cw, height: ch);
}
