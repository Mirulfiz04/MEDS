import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Length of the app-open animation, in seconds.
const double kMedsOpenSeconds = 2.3;

/// The MEDS logo (heart outline, pulse ending in a smile) and its opening
/// animation, drawn in the 1024x1024 space of docs/design/mockups/icon_concept.svg.
///
/// [t] is the animation time in seconds: 0 is the empty tile (what the native
/// launch screen shows), [kMedsOpenSeconds] is the finished logo. App icons are
/// rendered from this painter too (tool/brand_assets_test.dart).
class MedsLogoPainter extends CustomPainter {
  final double t;
  final bool rounded;

  const MedsLogoPainter({this.t = kMedsOpenSeconds, this.rounded = true});

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6A5AE0), Color(0xFF8B5CF6)],
  );

  static final Path heart = Path()
    ..moveTo(512, 780)
    ..cubicTo(330, 650, 230, 560, 230, 430)
    ..cubicTo(230, 340, 300, 270, 390, 270)
    ..cubicTo(445, 270, 490, 300, 512, 345)
    ..cubicTo(534, 300, 579, 270, 634, 270)
    ..cubicTo(724, 270, 794, 340, 794, 430)
    ..cubicTo(794, 560, 694, 650, 512, 780)
    ..close();

  static final Path trace = Path()
    ..moveTo(300, 470)
    ..lineTo(410, 470)
    ..lineTo(450, 400)
    ..lineTo(500, 540)
    ..lineTo(540, 450)
    ..lineTo(580, 450)
    ..quadraticBezierTo(640, 520, 700, 450);

  static const int _n = 80;

  static List<Offset> _sample(Path p) {
    final m = p.computeMetrics().first;
    return [
      for (var i = 0; i <= _n; i++)
        m.getTangentForOffset(m.length * i / _n)!.position
    ];
  }

  static final List<Offset> _tracePoints = _sample(trace);

  // The other two signals, which merge into the pulse: a face and a voice.
  static final List<Offset> _face = [
    for (var i = 0; i <= _n; i++)
      Offset(300 + 400 * i / _n,
          450 + 110 * (1 - math.pow(2 * i / _n - 1, 2).toDouble()))
  ];
  static final List<Offset> _voice = [
    for (var i = 0; i <= _n; i++)
      Offset(
          300 + 400 * i / _n,
          470 +
              70 *
                  math.sin(6 * math.pi * i / _n) *
                  math.sin(math.pi * i / _n))
  ];

  double _span(double from, double to) =>
      Curves.easeOut.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  void _draw(Canvas canvas, Path path, double amount, double width,
      [double opacity = 1]) {
    if (amount <= 0 || opacity <= 0) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: opacity);
    if (amount >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * amount), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024, size.height / 1024);
    const box = Rect.fromLTWH(0, 0, 1024, 1024);
    final fill = Paint()..shader = gradient.createShader(box);
    if (rounded) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(224)), fill);
    } else {
      canvas.drawRect(box, fill);
    }

    final merge = _span(0.95, 1.3);
    final ghost = 0.55 * (1 - _span(1.1, 1.35));
    for (final (points, from) in [(_face, 0.25), (_voice, 0.35)]) {
      final path = Path()
        ..addPolygon([
          for (var i = 0; i <= _n; i++)
            Offset.lerp(points[i], _tracePoints[i], merge)!
        ], false);
      _draw(canvas, path, _span(from, from + 0.5), 28, ghost);
    }
    _draw(canvas, trace, _span(0.45, 1.05), 40);
    _draw(canvas, heart, _span(1.1, 1.55), 44);
    canvas.restore();
  }

  @override
  bool shouldRepaint(MedsLogoPainter old) =>
      old.t != t || old.rounded != rounded;
}
