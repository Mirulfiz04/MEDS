import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Accent colour for the bottom navigation (matches the dashboard).
const Color medsNavAccent = MedsColors.accent;

/// The app's 5-slot bottom bar with a notched centre for the docked Live FAB.
/// Page indices: 0 Home · 1 History · 2 Insights · 3 Profile. The centre slot
/// is the "Live" label under the floating action button (supplied by the host
/// Scaffold), not a selectable destination.
class MedsBottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;

  const MedsBottomBar({super.key, required this.index, required this.onSelect});

  // Room kept for the docked Live button and its label, and the widest the
  // selected tab's pill grows.
  static const _centreGap = 72.0;
  static const _maxPill = 112.0;

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircularNotchedRectangle(),
      notchMargin: 7,
      height: MediaQuery.textScalerOf(context).scale(66),
      padding: EdgeInsets.zero,
      child: LayoutBuilder(builder: (context, c) {
        // Icon-only tabs share what the selected pill leaves over.
        final room = c.maxWidth - _centreGap;
        final hasPill = index >= 0 && index <= 3;
        final pill = hasPill ? (room - 3 * 48).clamp(0.0, _maxPill) : 0.0;
        final plain = (room - pill) / (hasPill ? 3 : 4);
        double w(int i) => i == index ? pill : plain;
        return Row(
          children: [
            // The ids are fixed so that renaming a tab does not break UI tests.
            _item(context, 0, w(0), 'nav_home', Icons.home_outlined, Icons.home,
                'Home'),
            _item(context, 1, w(1), 'nav_history', Icons.history_outlined,
                Icons.history, 'History'),
            const SizedBox(
              width: _centreGap,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Live',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: medsNavAccent)),
                ),
              ),
            ),
            _item(context, 2, w(2), 'nav_insights', Icons.insights_outlined,
                Icons.insights, 'Insights'),
            _item(context, 3, w(3), 'nav_profile', Icons.person_outline,
                Icons.person, 'Profile'),
          ],
        );
      }),
    );
  }

  Widget _item(BuildContext context, int i, double width, String id,
      IconData icon, IconData activeIcon, String label) {
    final selected = index == i;
    final color = selected ? medsNavAccent : MedsColors.mutedOf(context);
    return AnimatedContainer(
      key: Key('nav_pill_$i'),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      width: width,
      alignment: Alignment.center,
      child: Semantics(
        identifier: id,
        label: label,
        button: true,
        selected: selected,
        onTap: () => onSelect(i),
        excludeSemantics: true,
        child: InkWell(
          onTap: () => onSelect(i),
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: selected
                  ? medsNavAccent.withValues(alpha: 0.12)
                  : Colors.transparent,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(selected ? activeIcon : icon, color: color, size: 23),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Text(label,
                        style: TextStyle(
                            fontSize: 12,
                            color: color,
                            fontWeight: FontWeight.w600)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
