import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/widgets/tab_fade.dart';
import 'package:meds_flutter_no_python/models/app_notification.dart';
import 'package:meds_flutter_no_python/screens/notifications_screen.dart';
import 'package:meds_flutter_no_python/services/notification_service.dart';
import 'package:meds_flutter_no_python/viewmodels/live_session_controller.dart';
import 'package:meds_flutter_no_python/widgets/animated_fun.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';
import 'package:meds_flutter_no_python/widgets/notification_bell.dart';
import 'package:meds_flutter_no_python/widgets/session_status_banner.dart';

// Fixes from the owner's phone test (#133, #134, #135, #138).
void main() {
  Widget app(Widget child, {bool reduceMotion = false}) => MaterialApp(
        builder: (context, page) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: page!,
        ),
        home: Scaffold(body: Center(child: child)),
      );

  group('notification bell', () {
    setUp(() async {
      notifications.reset();
      for (var i = 0; i < 12; i++) {
        await notifications.add(
          AppNotification.draft(
              type: NotificationType.sessionCompleted,
              title: 'Session complete',
              message: 'Ready'),
          dedupeKey: '$i',
          optional: false,
          alsoPush: false,
        );
      }
    });
    tearDown(notifications.reset);

    testWidgets('the badge sits on the corner, clear of the bell',
        (tester) async {
      await tester.pumpWidget(app(const NotificationBell()));
      final bell =
          tester.getRect(find.byIcon(Icons.notifications_outlined));
      final badge = tester.getRect(find
          .ancestor(of: find.text('9+'), matching: find.byType(Container))
          .first);
      final covered = bell.intersect(badge);
      final area = covered.width <= 0 || covered.height <= 0
          ? 0.0
          : covered.width * covered.height;
      expect(area, lessThanOrEqualTo(bell.width * bell.height / 8));
    });

    testWidgets('tapping the bell, or its badge, opens the list',
        (tester) async {
      for (final target in [
        find.byIcon(Icons.notifications_outlined),
        find.text('9+'),
      ]) {
        await tester.pumpWidget(app(const NotificationBell()));
        await tester.tap(target, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(NotificationsScreen), findsOneWidget);
        expect(find.text('Session complete'), findsWidgets);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('motion', () {
    testWidgets('home cards appear at once', (tester) async {
      await tester.pumpWidget(app(const FadeSlideIn(
          delay: Duration(milliseconds: 300), child: Text('card'))));
      expect(tester.hasRunningAnimations, isFalse);
      expect(
          find.ancestor(
              of: find.text('card'),
              matching: find.byWidgetPredicate(
                  (w) => w is FadeTransition && w.opacity.value < 1)),
          findsNothing);
      await tester.pump(const Duration(seconds: 1)); // no pending timers
    });

    testWidgets('the live status dot does not pulse', (tester) async {
      await tester.pumpWidget(
          app(const SessionStatusBanner(status: LiveStatus.active)));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('looping decoration stops under reduce motion', (tester) async {
      await tester.pumpWidget(app(
          const Column(children: [WavingHand(), PulsingHeart(bpm: 72)]),
          reduceMotion: true));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the heartbeat still beats otherwise', (tester) async {
      await tester.pumpWidget(app(const PulsingHeart(bpm: 72)));
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
    });

    // Tab changes fade and slide gently; #138 did not mean instant.
    Widget tabs(int index, {bool reduceMotion = false}) => app(
        TabFade(
            index: index,
            child: IndexedStack(index: index, children: const [
              TextField(),
              Text('second'),
            ])),
        reduceMotion: reduceMotion);

    double opacity(WidgetTester tester) => tester
        .widget<FadeTransition>(find.descendant(
            of: find.byType(TabFade), matching: find.byType(FadeTransition)))
        .opacity
        .value;

    testWidgets('a tab change fades in over about 250 ms and keeps state',
        (tester) async {
      await tester.pumpWidget(tabs(0));
      expect(opacity(tester), 1); // nothing moves on first show
      await tester.enterText(find.byType(TextField), 'kept');
      await tester.pumpWidget(tabs(1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(tester), 1);
      await tester.pumpWidget(tabs(0));
      await tester.pumpAndSettle();
      expect(find.text('kept'), findsOneWidget);
    });

    testWidgets('no tab animation under reduce motion', (tester) async {
      await tester.pumpWidget(tabs(0, reduceMotion: true));
      await tester.pumpWidget(tabs(1, reduceMotion: true));
      expect(opacity(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    test('the app shell uses it', () {
      expect(File('lib/main.dart').readAsStringSync(), contains('TabFade('));
    });

    testWidgets('tab taps have no splash', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              bottomNavigationBar:
                  MedsBottomBar(index: 0, onSelect: (_) {}))));
      for (final ink in tester.widgetList<InkWell>(find.byType(InkWell))) {
        expect(ink.splashFactory, NoSplash.splashFactory);
      }
    });
  });

  // Native settings no widget test can see.
  group('Android settings', () {
    String read(String path) => File(path).readAsStringSync();

    test('the app is locked to portrait', () {
      expect(read('android/app/src/main/AndroidManifest.xml'),
          contains('android:screenOrientation="portrait"'));
      expect(read('tool/ios_permissions.sh'),
          contains('UIInterfaceOrientationPortrait'));
    });

    test('notifications use the MEDS mark, kept in release builds', () {
      expect(read('lib/services/local_notifications.dart'),
          contains("AndroidInitializationSettings('ic_stat_meds')"));
      expect(File('android/app/src/main/res/drawable/ic_stat_meds.xml')
          .existsSync(), isTrue);
      expect(read('android/app/src/main/res/raw/keep.xml'),
          contains('@drawable/ic_stat_meds'));
    });
  });
}
