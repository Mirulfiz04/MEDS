import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/app_notification.dart';
import 'package:meds_flutter_no_python/screens/notifications_screen.dart';
import 'package:meds_flutter_no_python/services/notification_service.dart';

class _Repo implements NotificationRepo {
  final List<AppNotification> store = [];
  bool offline = false;

  @override
  Future<List<AppNotification>> loadRecent({int limit = 100}) async {
    if (offline) throw Exception('offline');
    return List.of(store);
  }

  @override
  Future<AppNotification?> insert(AppNotification draft) async {
    if (offline) throw Exception('offline');
    store.add(draft);
    return draft;
  }

  @override
  Future<void> markRead(String notificationId) async {}

  @override
  Future<void> markAllRead() async {}
}

AppNotification _note(String title) => AppNotification.draft(
      type: NotificationType.weeklyTrend,
      title: title,
      message: 'm',
    );

void main() {
  test('a reload keeps the alert that never reached the server', () async {
    final repo = _Repo()..offline = true;
    final service = NotificationService(repo: repo);
    await service.add(_note('local only'), optional: false, alsoPush: false);

    repo
      ..offline = false
      ..store.add(_note('from another device'));
    await service.loadFromRepo();

    expect(service.items.map((n) => n.title),
        containsAll(['local only', 'from another device']));
    expect(service.loadFailed, isFalse);
  });

  testWidgets('opening the list loads it, and a failed load can be retried',
      (tester) async {
    final repo = _Repo()..offline = true;
    notifications
      ..reset()
      ..repo = repo;
    addTearDown(() => notifications
      ..reset()
      ..repo = null);

    await tester.pumpWidget(const MaterialApp(home: NotificationsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Could not refresh notifications'), findsOneWidget);
    expect(find.text('No notifications yet'), findsNothing);

    repo
      ..offline = false
      ..store.add(_note('Weekly trend'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Weekly trend'), findsOneWidget);
    expect(find.text('Could not refresh notifications'), findsNothing);
  });
}
