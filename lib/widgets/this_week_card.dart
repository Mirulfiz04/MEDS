import 'package:flutter/material.dart';

import '../models/insights_data.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Top of Home: how many sessions this week had results, the main emotion, one
/// bar split by each emotion's share, and a legend of the top three.
class ThisWeekCard extends StatelessWidget {
  final int sessions;
  final List<EmotionSlice> slices;

  const ThisWeekCard({super.key, required this.sessions, required this.slices});

  @override
  Widget build(BuildContext context) {
    final muted = MedsColors.mutedOf(context);
    final top = [...slices]..sort((a, b) => b.count.compareTo(a.count));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This Week',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 6),
          if (top.isEmpty || sessions == 0)
            Text('No sessions with results yet this week',
                style: TextStyle(color: muted, fontSize: 13))
          else ...[
            Text(
              '$sessions ${sessions == 1 ? 'session' : 'sessions'}'
              ' · mostly ${top.first.emotion}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                key: const Key('week_bar'),
                height: 12,
                child: Row(children: [
                  for (final s in top)
                    Expanded(
                        flex: s.count,
                        child: ColoredBox(
                            color: MedsColors.emotion(s.emotion),
                            child: const SizedBox.expand())),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, children: [
              for (final s in top.take(3)) _legend(s),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _legend(EmotionSlice s) {
    final c = MedsColors.emotion(s.emotion);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text('${MedsColors.emoji(s.emotion)} ${s.emotion} ',
          style: const TextStyle(fontSize: 13)),
      Text('${s.percent.round()}%',
          style:
              TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: c)),
    ]);
  }
}
