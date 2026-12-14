import 'package:flutter/material.dart';

import '../models/ai_insight.dart';
import '../models/detection_session.dart';
import '../services/ai_summary_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import 'insight_body.dart';
import 'ui_kit.dart';
import 'meds_loader.dart';

/// Shows the AI wellness insight stored against a session, tracking its status
/// (pending | processing | completed | failed) with a Retry action on failure.
/// Always framed as a wellness insight — never a medical diagnosis.
class SessionAiSummaryCard extends StatefulWidget {
  final DetectionSession session;
  const SessionAiSummaryCard({super.key, required this.session});

  @override
  State<SessionAiSummaryCard> createState() => _SessionAiSummaryCardState();
}

class _SessionAiSummaryCardState extends State<SessionAiSummaryCard> {
  static const _accent = MedsColors.accent;

  late String _status = widget.session.aiSummaryStatus;
  late AiInsight? _insight = widget.session.aiSummary;
  late String? _error = widget.session.aiSummaryError;
  bool _busy = false;

  @override
  void didUpdateWidget(SessionAiSummaryCard old) {
    super.didUpdateWidget(old);
    // The page re-reads the session while the insight is generated in the
    // background; follow it, unless this card is running its own request.
    if (!_busy &&
        (old.session.aiSummaryStatus != widget.session.aiSummaryStatus ||
            old.session.aiSummary != widget.session.aiSummary)) {
      _status = widget.session.aiSummaryStatus;
      _insight = widget.session.aiSummary;
      _error = widget.session.aiSummaryError;
    }
  }

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _status = 'processing';
      _error = null;
    });
    final insight = await AiSummaryService().generateForSession(
      widget.session.sessionId,
      userId: widget.session.userId,
    );
    String? reason; // the stored failure reason, e.g. "No readings to analyze."
    if (insight == null) {
      try {
        reason = (await SupabaseService().fetchSession(widget.session.sessionId))
            .aiSummaryError;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (insight != null) {
        _insight = insight;
        _status = 'completed';
      } else {
        _status = 'failed';
        _error = reason;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, size: 16, color: _accent),
              SizedBox(width: 6),
              Text('AI SESSION INSIGHT',
                  style: TextStyle(
                      color: MedsColors.mutedOf(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 12),
          _content(),
          // A finished insight carries its own note (InsightBody).
          if (_busy || _status != 'completed' || _insight == null) ...[
            const SizedBox(height: 10),
            Text(
              'This is a wellness insight to support self-awareness — not a '
              'medical diagnosis.',
              style:
                  TextStyle(color: MedsColors.mutedOf(context), fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _content() {
    if (_busy || _status == 'processing') {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            SizedBox(
                height: 18,
                width: 18,
                child: MedsLoader(strokeWidth: 2, color: _accent)),
            SizedBox(width: 12),
            Expanded(child: Text('Generating your AI insight…')),
          ],
        ),
      );
    }

    if (_status == 'completed' && _insight != null) {
      return InsightBody(insight: _insight!);
    }

    if (_status == 'failed') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Older rows may hold raw exception text; never show that.
            _error == 'No readings to analyze.'
                ? 'This session has no readings, so there is nothing to '
                    'analyse.'
                : _error == null || _error!.contains('Exception')
                    ? 'AI insight could not be generated. Please try again.'
                    : _error!,
            style: TextStyle(color: MedsColors.textOf(context, MedsColors.red), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _generate,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ),
        ],
      );
    }

    // pending / no summary yet
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Get an AI summary of how you felt during this session, with trends '
          'and a few personalized wellness tips.',
          style: TextStyle(color: MedsColors.mutedOf(context), fontSize: 13),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _generate,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Generate AI insight'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }
}
