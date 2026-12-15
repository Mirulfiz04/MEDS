import 'package:flutter/material.dart';

import '../models/insights_data.dart';
import 'overview_cards.dart';

/// Insights' top cards. Driven entirely by [InsightsData].
class InsightsSummaryCards extends StatelessWidget {
  final InsightsData data;
  const InsightsSummaryCards({super.key, required this.data});

  /// Change against the previous period; nothing when there is none to report.
  static String? _change(double pct) => pct.round() == 0
      ? null
      : '${pct < 0 ? '↓' : '↑'} ${pct.abs().round()}%';

  @override
  Widget build(BuildContext context) {
    final any = data.validSessions > 0;
    return OverviewCards(
      sessions: data.validSessions,
      avgHr: data.avgBpm > 0 ? data.avgBpm : null,
      emotion: any ? data.dominantEmotion : null,
      stress: any ? data.stressIndicator : null,
      heartNote: data.avgBpm > 0 ? _change(data.bpmDeltaPct) : null,
      emotionNote: any ? '${data.dominantPercent}%' : null,
      stressNote: any ? _change(data.stressDeltaPct) : null,
    );
  }
}
