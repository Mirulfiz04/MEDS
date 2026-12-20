import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'meds_bottom_bar.dart';

/// The website's navigation on a wide window, in place of the bottom bar.
/// Page indices and test ids are the bottom bar's.
const double _itemHeight = 46;
const double _slot = _itemHeight + 4; // item + the gap under it

class DesktopSidebar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onLive;
  final VoidCallback onSignOut;

  const DesktopSidebar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.onLive,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String id, IconData icon, IconData on, String label) =>
        _item(context, id, index == i ? on : icon, label, () => onSelect(i),
            selected: index == i);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: 208,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.only(left: 14, bottom: 24),
                  child: Text('MEDS',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: medsNavAccent)),
                ),
                Expanded(
                  child: ListView(
                    children: [
                      // One highlight that glides to the chosen item.
                      Stack(children: [
                        AnimatedPositioned(
                          key: const Key('nav_highlight'),
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          top: index.clamp(0, 3) * _slot,
                          left: 0,
                          right: 0,
                          height: _itemHeight,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 150),
                            opacity: index >= 0 && index <= 3 ? 1 : 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: medsNavAccent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        Column(children: [
                          tab(0, 'nav_home', Icons.home_outlined, Icons.home,
                              'Home'),
                          tab(1, 'nav_history', Icons.history_outlined,
                              Icons.history, 'History'),
                          tab(2, 'nav_insights', Icons.insights_outlined,
                              Icons.insights, 'Insights'),
                          tab(3, 'nav_profile', Icons.person_outline,
                              Icons.person, 'Profile'),
                        ]),
                      ]),
                      const SizedBox(height: 20),
                      _item(context, 'nav_live', Icons.center_focus_strong,
                          'Go Live', onLive,
                          color: medsNavAccent),
                    ],
                  ),
                ),
                _item(context, 'nav_sign_out', Icons.logout, 'Sign out',
                    onSignOut,
                    color: MedsColors.red),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, String id, IconData icon, String label,
      VoidCallback onTap,
      {bool selected = false, Color? color}) {
    final c =
        color ?? (selected ? medsNavAccent : MedsColors.mutedOf(context));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        identifier: id,
        button: true,
        selected: selected,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: _itemHeight,
              child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: c),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 14,
                            color: c,
                            fontWeight: selected || color != null
                                ? FontWeight.w600
                                : FontWeight.normal)),
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}
