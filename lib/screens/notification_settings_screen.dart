import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../services/browser_notifications.dart';
import '../services/notification_prefs.dart';
import '../services/web_push.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

/// Lets the user toggle which notifications they receive. Critical sensor and
/// camera warnings still appear as in-app status during an active session even
/// when their switch (and OS push) is off — noted on this page.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification settings')),
      body: ListenableBuilder(
        listenable: notificationPrefs,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (kIsWeb && BrowserNotifications.supported) ...[
              const _BrowserPermissionCard(),
              const SizedBox(height: 14),
            ],
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _switch(context, 
                    title: 'Sensor & Camera alerts',
                    subtitle:
                        'Disconnections, no-finger, camera and signal warnings',
                    value: notificationPrefs.sensorCamera,
                    onChanged: notificationPrefs.setSensorCamera,
                    icon: Icons.sensors,
                    color: MedsColors.teal,
                  ),
                  const Divider(height: 1),
                  _switch(context, 
                    title: 'Session completed',
                    subtitle: 'When a monitoring session finishes',
                    value: notificationPrefs.sessionCompleted,
                    onChanged: notificationPrefs.setSessionCompleted,
                    icon: Icons.check_circle_outline,
                    color: MedsColors.green,
                  ),
                  const Divider(height: 1),
                  _switch(context, 
                    title: 'AI summary ready',
                    subtitle: 'When your AI session insight is generated',
                    value: notificationPrefs.aiSummary,
                    onChanged: notificationPrefs.setAiSummary,
                    icon: Icons.auto_awesome,
                    color: MedsColors.purple,
                  ),
                  const Divider(height: 1),
                  _switch(context, 
                    title: 'Weekly emotional trends',
                    subtitle: 'A weekly summary comparing this week to last',
                    value: notificationPrefs.weeklyTrend,
                    onChanged: notificationPrefs.setWeeklyTrend,
                    icon: Icons.insights_outlined,
                    color: MedsColors.blue,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: MedsColors.amber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: MedsColors.amber.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: MedsColors.amber),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'For your safety, critical sensor and camera warnings still '
                      'appear on-screen during an active session even if these '
                      'switches are off.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switch(BuildContext context, {
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
    required Color color,
  }) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      activeThumbColor: color,
      secondary: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
      subtitle: Text(subtitle,
          style: TextStyle(fontSize: 12, color: MedsColors.mutedOf(context))),
    );
  }
}

/// Website only: the browser must be asked from a tap before MEDS can show
/// OS notifications (the app asks at startup instead).
class _BrowserPermissionCard extends StatefulWidget {
  const _BrowserPermissionCard();

  @override
  State<_BrowserPermissionCard> createState() => _BrowserPermissionCardState();
}

class _BrowserPermissionCardState extends State<_BrowserPermissionCard> {
  String _permission = BrowserNotifications.permission;

  Future<void> _ask() async {
    final p = await BrowserNotifications.requestPermission();
    if (mounted) setState(() => _permission = p);
    if (p == 'granted') await WebPush.enable();
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = switch (_permission) {
      'granted' => 'On for this browser.',
      'denied' => 'Blocked. Allow notifications for this site in your '
          "browser's site settings, then reload the page.",
      _ => 'Get these notifications on this computer, including ones from '
          'your phone while this site is closed.',
    };
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: const Icon(Icons.notifications_active_outlined),
        title: const Text('Browser notifications'),
        subtitle: Text(subtitle),
        trailing: _permission == 'default'
            ? FilledButton(onPressed: _ask, child: const Text('Allow'))
            : null,
      ),
    );
  }
}
