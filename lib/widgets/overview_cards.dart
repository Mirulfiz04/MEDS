import 'package:flutter/material.dart';

import '../models/stress_level.dart';
import '../services/sensor_config.dart';
import '../theme/app_theme.dart';

/// The four overview cards, shared by Home and Insights so both read the same.
/// Each note is one optional line under a value.
class OverviewCards extends StatelessWidget {
  final int sessions;
  final int? avgHr;
  final String? emotion;
  final double? stress;
  final String? sessionsNote;
  final String? heartNote;
  final String? emotionNote;
  final String? stressNote;
  final Color? heartNoteColor;
  final Color? stressNoteColor;

  const OverviewCards({
    super.key,
    required this.sessions,
    required this.avgHr,
    required this.emotion,
    required this.stress,
    this.sessionsNote,
    this.heartNote,
    this.emotionNote,
    this.stressNote,
    this.heartNoteColor,
    this.stressNoteColor,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
      valueListenable: heartRateOn, builder: (_, on, __) => _row(on));

  Widget _row(bool heartRate) {
    final cards = [
      OverviewCard(
        icon: Icons.event_note,
        color: MedsColors.purple,
        label: 'Sessions',
        value: '$sessions',
        note: sessionsNote,
      ),
      if (heartRate)
      OverviewCard(
        icon: Icons.favorite,
        color: MedsColors.pink,
        label: 'Heart rate',
        value: avgHr != null ? '$avgHr' : '--',
        unit: 'BPM',
        note: heartNote,
        noteColor: heartNoteColor,
      ),
      OverviewCard(
        icon: Icons.mood,
        color: MedsColors.greenDark,
        label: 'Emotion',
        value: emotion ?? '--',
        small: true,
        note: emotionNote,
      ),
      OverviewCard(
        icon: Icons.speed,
        color: MedsColors.amber,
        label: 'Stress',
        value: stress != null ? stressLevelOfIndex(stress!) : '--',
        small: true,
        note: stressNote,
        noteColor: stressNoteColor,
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }
}

/// Every line has a fixed height (scaled with the text size), so all four cards
/// are the same height whatever they hold.
class OverviewCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? unit;
  final String? note;
  final Color? noteColor;
  final bool small;

  const OverviewCard({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.unit,
    this.note,
    this.noteColor,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final muted = MedsColors.mutedOf(context);
    // Shrinks a long line ("Moderate" at 125% text) instead of cutting it.
    Widget line(double height, Widget child) => SizedBox(
          height: scaler.scale(height),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: child)),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: softShadow(context),
      ),
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: 8),
          line(18, Text(label, style: TextStyle(fontSize: 12, color: muted))),
          line(
            26,
            Text.rich(
              TextSpan(
                text: value,
                style: TextStyle(
                    fontSize: small ? 14 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface),
                children: [
                  if (unit != null)
                    TextSpan(
                        text: ' $unit',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                            color: muted)),
                ],
              ),
              maxLines: 1,
            ),
          ),
          line(
              18,
              Text(note ?? '',
                  style: TextStyle(fontSize: 12, color: noteColor ?? muted))),
        ],
      ),
    );
  }
}
