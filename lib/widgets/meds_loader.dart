import 'package:flutter/material.dart';

import 'meds_logo.dart';

/// The MEDS loading animation: the logo's pulse draws across, then wipes away.
/// Takes the same arguments as the spinner it replaces. Larger than a button
/// spinner it also shows the heart outline.
class MedsLoader extends StatefulWidget {
  final Color? color;
  final double strokeWidth;

  const MedsLoader({super.key, this.color, this.strokeWidth = 4});

  @override
  State<MedsLoader> createState() => _MedsLoaderState();
}

class _MedsLoaderState extends State<MedsLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 0.5; // the whole pulse, still
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        child: CustomPaint(
          painter: _LoaderPainter(
            _c,
            widget.color ?? Theme.of(context).colorScheme.primary,
            widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _LoaderPainter extends CustomPainter {
  final Animation<double> t;
  final Color color;
  final double strokeWidth;

  _LoaderPainter(this.t, this.color, this.strokeWidth) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final withHeart = side >= 32;
    // With the heart, fit the logo mark; without it, fit just the wide pulse.
    final view = withHeart
        ? const Rect.fromLTWH(208, 221, 608, 608)
        : const Rect.fromLTWH(280, 250, 440, 440);
    final scale = side / view.width;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-view.center.dx, -view.center.dy);

    Paint stroke(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth.clamp(2.0, 3.0) / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: alpha);

    if (withHeart) canvas.drawPath(MedsLogoPainter.heart, stroke(0.25));
    canvas.drawPath(MedsLogoPainter.trace, stroke(0.25));
    final m = MedsLogoPainter.trace.computeMetrics().first;
    final head = (t.value * 2).clamp(0.0, 1.0);
    final tail = (t.value * 2 - 1).clamp(0.0, 1.0);
    if (head > tail) {
      canvas.drawPath(
          m.extractPath(m.length * tail, m.length * head), stroke(1));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LoaderPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
