import 'package:flutter/material.dart';

/// A gentle fade with a slight rise when [index] changes. It only animates its
/// child, never rebuilds it, so an IndexedStack underneath keeps every tab's
/// state. Off when the system asks for no animations.
class TabFade extends StatefulWidget {
  final int index;
  final Widget child;
  const TabFade({super.key, required this.index, required this.child});

  @override
  State<TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 250), value: 1);
  late final CurvedAnimation _eased =
      CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _slide =
      Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(_eased);

  @override
  void didUpdateWidget(TabFade old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _eased.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _eased,
        child: SlideTransition(position: _slide, child: widget.child),
      );
}
