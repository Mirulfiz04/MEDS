import 'package:flutter/material.dart';

import '../models/ai_insight.dart';
import '../models/emotion_reading.dart';
import '../services/ai_service.dart';
import '../theme/app_theme.dart';
import 'insight_body.dart';
import 'ui_kit.dart';
import 'meds_loader.dart';

const Color _accent = MedsColors.accent;

typedef InsightGenerator = Future<AiInsight> Function(List<EmotionReading>);

enum _State { loading, done, error }

/// AI wellness-insight card. Gated by [enough]; generates via [generate]
/// (defaults to [AiService.generateInsight], injectable for tests). Shows a
/// loading state, a retry on failure, and a "View Full Insight" sheet for the
/// detailed report. Framed as a wellness insight, never a diagnosis.
class InsightsAiCard extends StatefulWidget {
  final bool enough;
  final Future<List<EmotionReading>> Function() fetchReadings;
  final InsightGenerator? generate;

  /// Changes whenever the period changes, triggering regeneration.
  final Object? regenerateKey;

  const InsightsAiCard({
    super.key,
    required this.enough,
    required this.fetchReadings,
    this.generate,
    this.regenerateKey,
  });

  @override
  State<InsightsAiCard> createState() => _InsightsAiCardState();
}

class _InsightsAiCardState extends State<InsightsAiCard> {
  _State _state = _State.loading;
  AiInsight? _insight;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.enough) _generate();
  }

  @override
  void didUpdateWidget(covariant InsightsAiCard old) {
    super.didUpdateWidget(old);
    if (widget.enough && widget.regenerateKey != old.regenerateKey) {
      _generate();
    }
  }

  Future<void> _generate() async {
    setState(() {
      _state = _State.loading;
      _error = null;
    });
    try {
      final readings = await widget.fetchReadings();
      if (readings.isEmpty) {
        throw const AiException('Not enough valid detections to analyze.');
      }
      final gen = widget.generate ?? AiService().generateInsight;
      final insight = await gen(readings);
      if (!mounted) return;
      setState(() {
        _insight = insight;
        _state = _State.done;
      });
    } on AiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _state = _State.error;
      });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'Something went wrong generating your insight.';
        _state = _State.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.auto_awesome, size: 17, color: _accent),
              SizedBox(width: 6),
              Text('AI Insight',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 12),
          _content(),
        ],
      ),
    );
  }

  Widget _content() {
    if (!widget.enough) {
      return Text(
        'More completed sessions are required to generate a reliable insight.',
        style: TextStyle(color: MedsColors.mutedOf(context), fontSize: 13, height: 1.4),
      );
    }
    switch (_state) {
      case _State.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            SizedBox(
                height: 18,
                width: 18,
                child: MedsLoader(strokeWidth: 2, color: _accent)),
            SizedBox(width: 12),
            Expanded(child: Text('Generating your wellness insight…')),
          ]),
        );
      case _State.error:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_error ?? 'Could not generate an insight.',
                style: TextStyle(color: MedsColors.textOf(context, MedsColors.red), fontSize: 13)),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _generate,
                style: FilledButton.styleFrom(backgroundColor: _accent),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ),
          ],
        );
      case _State.done:
        return InsightBody(insight: _insight!);
    }
  }
}
