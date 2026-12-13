import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ui_kit.dart';

const String _releasesUrl = 'https://github.com/Mirulfiz04/MEDS/releases/latest';

/// Shown on the web build when live detection can't run in this browser: no
/// webcam, or camera access was blocked ([noCamera]). One widget so the wording
/// and look can be restyled in one place.
class MobileOnlyScreen extends StatelessWidget {
  final String title;

  /// Switches the main tab (1 = History) after closing this screen.
  final ValueChanged<int>? onOpenTab;

  /// The browser has no webcam or blocked it, so a web session can't start.
  final bool noCamera;

  const MobileOnlyScreen(
      {super.key, this.title = 'Live session', this.onOpenTab, this.noCamera = false});

  @override
  Widget build(BuildContext context) {
    // The APK can't be installed on iPhone/iPad, so don't offer it there.
    final iOS = defaultTargetPlatform == TargetPlatform.iOS;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(
        icon: noCamera ? Icons.videocam_off_outlined : Icons.phone_android,
        title: noCamera
            ? 'No camera available'
            : 'Live detection works in the Android app',
        message: noCamera
            ? 'Live sessions on the website read your face through the '
                'webcam. Allow camera access for this site in your browser '
                '(or connect a webcam), then start the session again. The '
                'voice check-in and heart-rate sensor need the Android app.'
                '${iOS ? ' The app is Android-only for now.' : ''}'
            : 'Emotion detection, the voice check-in and the heart-rate '
                'sensor run on your phone. Sessions you record there show up '
                'here, so you can review them on this screen.'
                '${iOS ? ' The app is Android-only for now.' : ''}',
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                if (!iOS)
                  FilledButton.icon(
                    onPressed: () => launchUrl(Uri.parse(_releasesUrl),
                        webOnlyWindowName: '_blank'),
                    icon: const Icon(Icons.download),
                    label: const Text('Get the Android app'),
                  ),
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).maybePop();
                    onOpenTab?.call(1);
                  },
                  child: const Text('View my sessions'),
                ),
              ],
            ),
            if (!iOS) ...[
              const SizedBox(height: 12),
              // Selectable so laptop users can copy the link to their phone.
              const SelectableText(_releasesUrl,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}
