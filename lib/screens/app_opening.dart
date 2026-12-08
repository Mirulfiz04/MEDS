import 'package:flutter/material.dart';

import '../widgets/meds_loader.dart';
import '../widgets/meds_logo.dart';

/// Plays the MEDS opening animation while [ready] loads, then shows the app.
///
/// Startup runs underneath, so the animation only adds time when loading is
/// faster than it; a tap skips the rest. With reduced motion on, the finished
/// logo is shown only until the app is ready.
class AppOpening extends StatefulWidget {
  final Future<Widget> ready;

  const AppOpening({super.key, required this.ready});

  /// Matches the Android and web launch screens, so the first frame does not jump.
  static const background = Color(0xFFF5F7FA);
  static const double tileSize = 88;

  @override
  State<AppOpening> createState() => _AppOpeningState();
}

class _AppOpeningState extends State<AppOpening>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kMedsOpenSeconds * 1000).round()),
  );
  Widget? _app;
  bool _played = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    widget.ready.then(
      (app) {
        if (mounted) setState(() => _app = app);
      },
      onError: (Object e, StackTrace s) => FlutterError.reportError(
          FlutterErrorDetails(exception: e, stack: s, library: 'app startup')),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      _played = true;
    } else {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _played = true);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    if (app != null && _played) return app;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _c.value = 1;
          _played = true;
        }),
        child: ColoredBox(
          color: AppOpening.background,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => _frame(_c.value * kMedsOpenSeconds),
          ),
        ),
      ),
    );
  }

  Widget _frame(double t) {
    double span(double from, double to) =>
        Curves.easeOut.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: Semantics(
            label: 'MEDS',
            image: true,
            child: CustomPaint(
              size: const Size.square(AppOpening.tileSize),
              painter: MedsLogoPainter(t: t),
            ),
          ),
        ),
        // Below the centred tile, which stays where the launch screen drew it.
        Center(
          child: Transform.translate(
            offset: Offset(0, 80 + 6 * (1 - span(1.0, 1.4))),
            child: ExcludeSemantics(
              child: Opacity(
                opacity: span(1.0, 1.4),
                child: const Text('MEDS',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1B2333),
                        decoration: TextDecoration.none)),
              ),
            ),
          ),
        ),
        // Startup slower than the animation: keep something moving.
        if (_played)
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 260),
              child: SizedBox.square(
                  dimension: 48,
                  child: MedsLoader(color: Color(0xFF6A5AE0))),
            ),
          ),
        // The six steps of a MEDS session, filling in order.
        Positioned(
          left: 0,
          right: 0,
          bottom: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 20,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                        const Color(0xFFD5DBE6),
                        const Color(0xFF6A5AE0),
                        span(1.5 + i * 0.12, 1.62 + i * 0.12)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
