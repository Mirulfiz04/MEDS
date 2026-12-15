import 'package:flutter/material.dart';

import '../widgets/meds_loader.dart';
import '../widgets/meds_logo.dart';
import '../widgets/opening_logo_target.dart';

/// Plays the MEDS opening animation while [ready] loads, then shows the app.
///
/// Startup runs underneath, so the animation only adds time when loading is
/// faster than it; a tap skips the rest. With reduced motion on, the finished
/// logo is shown only until the app is ready.
///
/// When the app is ready the logo glides to the page's own logo (see
/// [OpeningLogoTarget]) while the rest fades away; a page without one gets a
/// short fade instead. [waitForLogo] says the first page will show a logo, so
/// the glide waits a moment for it to appear.
class AppOpening extends StatefulWidget {
  final Future<Widget> ready;
  final bool Function()? waitForLogo;

  const AppOpening({super.key, required this.ready, this.waitForLogo});

  /// Matches the Android and web launch screens, so the first frame does not jump.
  static const background = Color(0xFFF5F7FA);
  static const double tileSize = 88;

  @override
  State<AppOpening> createState() => _AppOpeningState();
}

class _AppOpeningState extends State<AppOpening>
    with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (kMedsOpenSeconds * 1000).round()),
  );
  late final AnimationController _g = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 550));
  late final AnimationController _wait = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 300));
  final _appKey = GlobalKey();
  Widget? _app;
  bool _played = false;
  bool _started = false;
  bool _reduced = false;
  bool _glideQueued = false;
  bool _going = false;
  bool _glideDone = false;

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
      _reduced = true;
    } else {
      _c.forward().whenComplete(() {
        if (mounted) setState(() => _played = true);
      });
    }
  }

  @override
  void dispose() {
    if (_glideQueued && !_glideDone) OpeningLogoTarget.hidden.value = false;
    _c.dispose();
    _g.dispose();
    _wait.dispose();
    super.dispose();
  }

  void _begin() {
    if (!mounted) return;
    OpeningLogoTarget.hidden.value = true;
    if (widget.waitForLogo?.call() != true || OpeningLogoTarget.rect() != null) {
      return _go();
    }
    _wait.addListener(() {
      if (_wait.isAnimating && OpeningLogoTarget.rect() != null) _go();
    });
    _wait.forward().whenComplete(_go);
  }

  void _go() {
    if (_going || !mounted) return;
    _going = true;
    _wait.stop();
    _g.forward().whenComplete(() {
      OpeningLogoTarget.hidden.value = false;
      if (mounted) setState(() => _glideDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    if (app != null && _played) {
      if (!_reduced && !_glideQueued) {
        _glideQueued = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
      }
      // The app keeps its key, so it is never rebuilt when the cover goes.
      return Stack(
        textDirection: TextDirection.ltr,
        alignment: Alignment.topLeft,
        fit: StackFit.expand,
        children: [
          KeyedSubtree(key: _appKey, child: app),
          if (!_reduced && !_glideDone)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _g,
                builder: (context, _) => _glideFrame(_g.value),
              ),
            ),
        ],
      );
    }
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

  /// The opening's last frame turning into the app: the logo moves to the
  /// page's logo (or shrinks and fades when there is none), the rest fades.
  Widget _glideFrame(double p) {
    final size = MediaQuery.sizeOf(context);
    const tile = AppOpening.tileSize;
    final from = Rect.fromCenter(
        center: size.center(Offset.zero), width: tile, height: tile);
    final to = OpeningLogoTarget.rect();
    final move = Curves.easeInOutCubic.transform(p);
    final Rect logo;
    var opacity = 1.0;
    if (to != null) {
      logo = Rect.lerp(from, to, move)!;
    } else {
      final side = tile * (1 - 0.15 * move);
      logo = Rect.fromCenter(center: from.center, width: side, height: side);
      opacity = 1 - move;
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 1 - Curves.easeOut.transform(p),
            child: ColoredBox(
              color: AppOpening.background,
              child: _frame(kMedsOpenSeconds, glide: true),
            ),
          ),
          Positioned.fromRect(
            rect: logo,
            child: Opacity(
              opacity: opacity,
              child: const ExcludeSemantics(
                child: CustomPaint(
                    key: ValueKey('opening-logo'), painter: MedsLogoPainter()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _frame(double t, {bool glide = false}) {
    double span(double from, double to) =>
        Curves.easeOut.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!glide)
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
        if (_played && !glide)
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
