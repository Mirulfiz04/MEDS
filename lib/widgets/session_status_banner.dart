import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../viewmodels/live_session_controller.dart';

/// Green/amber status banner with an indicator dot, reflecting the
/// current [LiveStatus].
class SessionStatusBanner extends StatelessWidget {
  final LiveStatus status;
  const SessionStatusBanner({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, color, icon) = switch (status) {
      LiveStatus.active => (
          'Session Active',
          'Live Monitoring in Progress',
          MedsColors.greenDark,
          Icons.monitor_heart_outlined
        ),
      LiveStatus.paused => (
          'Session Paused',
          'Recording is paused',
          MedsColors.amber,
          Icons.pause_circle_outline
        ),
      LiveStatus.sensorWarning => (
          'Sensor Warning',
          'Check the warning below',
          MedsColors.amber,
          Icons.warning_amber_rounded
        ),
      LiveStatus.ending => (
          'Ending Session',
          'Saving your data…',
          MedsColors.mutedOf(context),
          Icons.hourglass_top
        ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: color, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(
                        color: MedsColors.mutedOf(context), fontSize: 12.5)),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
        ],
      ),
    );
  }
}
