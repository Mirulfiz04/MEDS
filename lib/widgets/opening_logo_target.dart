import 'package:flutter/material.dart';

/// Marks where a page draws its own MEDS logo. The opening animation glides its
/// logo here, and this logo stays hidden until the glide has arrived.
class OpeningLogoTarget extends StatefulWidget {
  final Widget child;
  const OpeningLogoTarget({super.key, required this.child});

  /// True while the opening logo is on its way, so there is only one logo.
  static final ValueNotifier<bool> hidden = ValueNotifier(false);

  static GlobalKey? _current;

  /// Where the page's logo is on screen, or null when no page shows one.
  static Rect? rect() {
    final box = _current?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  State<OpeningLogoTarget> createState() => _OpeningLogoTargetState();
}

class _OpeningLogoTargetState extends State<OpeningLogoTarget> {
  final _key = GlobalKey();

  @override
  void initState() {
    super.initState();
    OpeningLogoTarget._current = _key;
  }

  @override
  void dispose() {
    if (OpeningLogoTarget._current == _key) OpeningLogoTarget._current = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: OpeningLogoTarget.hidden,
        builder: (context, hidden, child) =>
            Opacity(opacity: hidden ? 0 : 1, child: child),
        child: KeyedSubtree(key: _key, child: widget.child),
      );
}
