import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'page_column.dart';
import 'notification_bell.dart';

/// The top bar shared by Home, History, Insights and Profile, so the title and
/// buttons stay in the same place when switching tabs.
class TabTopBar extends StatelessWidget {
  final String title;

  final String? subtitle;
  final Widget? titleTrailing;

  /// Icon buttons shown before the bell.
  final List<Widget> actions;

  /// Replaces the menu button (History's selection mode uses a close button).
  final Widget? leading;

  /// Replaces [actions] and the bell.
  final Widget? trailing;

  const TabTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.titleTrailing,
    this.actions = const [],
    this.leading,
    this.trailing,
  });

  static Widget _boxed(BuildContext context, Widget child) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          boxShadow: softShadow(context),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: ConstrainedBox(
        // A minimum, so large text can grow the bar instead of being clipped.
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            // The desktop sidebar does the menu's job.
            if (leading != null || !DesktopShell.of(context)) ...[
              _boxed(
                context,
                leading ??
                    IconButton(
                      icon: const Icon(Icons.menu, color: MedsColors.accent),
                      tooltip: 'Menu',
                      onPressed: () => Scaffold.of(context).openDrawer(),
                    ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (titleTrailing != null) ...[
                        const SizedBox(width: 6),
                        titleTrailing!,
                      ],
                    ],
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: MedsColors.mutedOf(context), fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (trailing != null)
              trailing!
            else
              for (final (i, action)
                  in [...actions, const NotificationBell()].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                _boxed(context, action),
              ],
          ],
        ),
      ),
    );
  }
}
