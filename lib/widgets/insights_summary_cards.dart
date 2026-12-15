import 'package:flutter/material.dart';

import '../models/insights_data.dart';
import '../theme/app_theme.dart';
import 'overview_cards.dart';

/// Insights' top cards. Driven entirely by [InsightsData].
class InsightsSummaryCards extends StatelessWidget {
  final InsightsData data;
  const InsightsSummaryCards({super.key, required this.data});

  /// Change against the previous period; nothing when there is none to report.
  static String? _change(double pct) => pct.round() == 0
      ? null
      : '${pct < 0 ? '↓' : '↑'} ${pct.abs().round()}%';

  /// For heart rate and stress a fall is good (green), a rise a caution.
  static Color _changeColor(double pct) =>
      pct < 0 ? MedsColors.greenDark : MedsColors.amber;

  @override
  Widget build(BuildContext context) {
    final any = data.validSessions > 0;
    return OverviewCards(
      sessions: data.validSessions,
      avgHr: data.avgBpm > 0 ? data.avgBpm : null,
      emotion: any ? data.dominantEmotion : null,
      stress: any ? data.stressIndicator : null,
      heartNote: data.avgBpm > 0 ? _change(data.bpmDeltaPct) : null,
      heartNoteColor: _changeColor(data.bpmDeltaPct),
      emotionNote: any ? '${data.dominantPercent}% of valid' : null,
      stressNote: any ? _change(data.stressDeltaPct) : null,
      stressNoteColor: _changeColor(data.stressDeltaPct),
    );
  }
}
