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

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircularNotchedRectangle(),
      notchMargin: 7,
      height: MediaQuery.textScalerOf(context).scale(66),
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          // The ids are fixed so that renaming a tab does not break UI tests.
          _item(context, 0, 'nav_home', Icons.home_outlined, Icons.home, 'Home'),
          _item(context, 1, 'nav_history', Icons.history_outlined, Icons.history,
              'History'),
          const Expanded(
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
          _item(context, 2, 'nav_insights', Icons.insights_outlined, Icons.insights,
              'Insights'),
          _item(context, 3, 'nav_profile', Icons.person_outline, Icons.person,
              'Profile'),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, 
      int i, String id, IconData icon, IconData activeIcon, String label) {
    final selected = index == i;
    final color = selected ? medsNavAccent : MedsColors.mutedOf(context);
    return Expanded(
      child: Semantics(
        identifier: id,
        button: true,
        selected: selected,
        child: InkWell(
          onTap: () => onSelect(i),
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? activeIcon : icon, color: color, size: 23),
                const SizedBox(height: 3),
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
