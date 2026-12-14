import 'package:flutter/material.dart';

import '../models/ai_insight.dart';
import '../theme/app_theme.dart';

/// A completed [AiInsight], short first: stress level, summary and one thing to
/// try. The rest is behind "More". The not-medical-advice note always shows.
class InsightBody extends StatefulWidget {
  final AiInsight insight;
  const InsightBody({super.key, required this.insight});

  @override
  State<InsightBody> createState() => _InsightBodyState();
}

class _InsightBodyState extends State<InsightBody> {
  bool _open = false;

  static const _text = TextStyle(fontSize: 14, height: 1.45);
  static const _heading = TextStyle(fontWeight: FontWeight.bold, fontSize: 13);

  @override
  Widget build(BuildContext context) {
    final i = widget.insight;
    final color = MedsColors.stress(i.stressLevel);
    final tips = i.moreTips;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text('AI estimate: ${i.stressLevel} stress',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 12)),
        ),
        const SizedBox(height: 12),
        Text(i.emotionalSummary, style: _text),
        if (i.suggestion.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Try this', style: _heading),
          const SizedBox(height: 4),
          Text(i.suggestion, style: _text),
        ],
        if (i.trendAnalysis.isNotEmpty || tips.isNotEmpty) ...[
          TextButton(
            onPressed: () => setState(() => _open = !_open),
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
                padding: EdgeInsets.zero),
            child: Text(_open ? 'Less' : 'More'),
          ),
          if (_open) ...[
            if (i.trendAnalysis.isNotEmpty) ...[
              const Text('How things changed', style: _heading),
              const SizedBox(height: 4),
              Text(i.trendAnalysis, style: _text),
              const SizedBox(height: 10),
            ],
            if (tips.isNotEmpty) ...[
              const Text('More tips', style: _heading),
              for (final tip in tips)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  ', style: _text),
                      Expanded(child: Text(tip, style: _text)),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ],
        ] else
          const SizedBox(height: 10),
        Text(
          'This is a wellness insight to support self-awareness — not a medical '
          'diagnosis.',
          style: TextStyle(color: MedsColors.mutedOf(context), fontSize: 12),
        ),
      ],
    );
  }
}
