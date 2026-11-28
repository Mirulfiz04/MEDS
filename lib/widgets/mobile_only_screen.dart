import 'package:flutter/material.dart';

import 'ui_kit.dart';

/// Shown on the web build in place of features that need the phone's camera
/// model, microphone model or Bluetooth sensor (live detection). One widget so
/// the wording and look can be restyled in one place.
class MobileOnlyScreen extends StatelessWidget {
  final String title;

  const MobileOnlyScreen({super.key, this.title = 'Live session'});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(
        icon: Icons.phone_android,
        title: 'Live detection is available in the Android app',
        message: 'Emotion detection, the voice check-in and the heart-rate '
            'sensor run on your phone. On the web you can still view your '
            'history, insights and profile.',
        action: FilledButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Back'),
        ),
      ),
    );
  }
}
