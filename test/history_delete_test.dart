import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meds_flutter_no_python/models/session_summary.dart';
import 'package:meds_flutter_no_python/screens/history_screen.dart';
import 'package:meds_flutter_no_python/services/session_repository.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/viewmodels/history_view_model.dart';
import 'package:meds_flutter_no_python/widgets/page_column.dart';
import 'package:meds_flutter_no_python/widgets/session_history_card.dart';

class _Repo implements SessionRepository {
  final List<SessionSummary> data;
  _Repo(this.data);
  @override
  Future<List<SessionSummary>> loadSessions() async => List.of(data);
}

// Minutes, not hours, back from now: the default History filter is Today.
final _now = DateTime.now();

SessionSummary mk(String id, int minutesAgo) {
  final start = _now.subtract(Duration(seconds: minutesAgo));
  return SessionSummary(
    sessionId: id,
    userId: 'u',
    startTime: start,
    endTime: start.add(const Duration(minutes: 5)),
    duration: const Duration(minutes: 5),
    dominantEmotion: 'Happy',
    emotionConfidence: 88,
    averageBpm: 78,
    minimumBpm: 70,
    maximumBpm: 90,
    finalState: 'Calm',
    aiSummaryStatus: AiSummaryStatus.completed,
    aiSummary: null,
    status: 'completed',
    createdAt: start,
  );
}

/// Records every delete call; [ok] decides the result.
class FakeDeleter {
  final calls = <String>[];
  bool ok = true;
  Future<bool> call(String id) async {
    calls.add(id);
    return ok;
  }
}

Future<HistoryViewModel> loaded(FakeDeleter d) async {
  final vm = HistoryViewModel(
    repository: _Repo([mk('a', 10), mk('b', 20), mk('c', 30)]),
    clock: () => _now,
    deleter: d.call,
  );
  await vm.load();
  return vm;
}

List<String> ids(HistoryViewModel vm) =>
    vm.filtered.map((s) => s.sessionId).toList();

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });

  testWidgets('a swiped session is hidden for 5 s, then really deleted',
      (t) async {
    final d = FakeDeleter();
    final vm = await loaded(d);
    vm.scheduleDelete('b');
    expect(ids(vm), ['a', 'c']);
    await t.pump(const Duration(seconds: 4));
    expect(d.calls, isEmpty);
    expect(ids(vm), ['a', 'c']);
    await t.pump(const Duration(seconds: 2));
    expect(d.calls, ['b']);
    expect(ids(vm), ['a', 'c']);
    vm.dispose();
  });

  testWidgets('Undo brings it back and never calls the network', (t) async {
    final d = FakeDeleter();
    final vm = await loaded(d);
    vm.scheduleDelete('b');
    vm.undoDelete('b');
    expect(ids(vm), ['a', 'b', 'c']);
    await t.pump(const Duration(seconds: 10));
    expect(d.calls, isEmpty);
    vm.dispose();
  });

  testWidgets('Undo while the delete is already out does nothing', (t) async {
    final gate = Completer<bool>();
    final vm = HistoryViewModel(
      repository: _Repo([mk('a', 10), mk('b', 20)]),
      clock: () => _now,
      deleter: (_) => gate.future,
    );
    await vm.load();
    vm.scheduleDelete('a');
    await t.pump(const Duration(seconds: 6)); // request sent, no answer yet
    vm.undoDelete('a');
    expect(ids(vm), ['b']); // the row must not flicker back
    gate.complete(true);
    await t.pump();
    expect(ids(vm), ['b']);
    vm.dispose();
  });

  testWidgets('a failed delete puts the row back and reports it', (t) async {
    final d = FakeDeleter()..ok = false;
    final vm = await loaded(d);
    String? msg;
    vm.onDeleteFailed = (m) => msg = m;
    vm.scheduleDelete('b');
    await t.pump(const Duration(seconds: 6));
    expect(d.calls, ['b']);
    expect(ids(vm), ['a', 'b', 'c']);
    expect(msg, isNotNull);
    vm.dispose();
  });

  testWidgets('leaving the page deletes pending sessions straight away',
      (t) async {
    final d = FakeDeleter();
    final vm = await loaded(d);
    vm.scheduleDelete('b');
    vm.flushPending();
    expect(d.calls, ['b']);
    await t.pump(const Duration(seconds: 10));
    expect(d.calls, ['b']); // the timer must not delete it a second time
    vm.dispose();
  });

  testWidgets('a second swipe commits the first one immediately', (t) async {
    final d = FakeDeleter();
    final vm = await loaded(d);
    vm.scheduleDelete('a');
    vm.scheduleDelete('b');
    expect(d.calls, ['a']);
    expect(ids(vm), ['c']);
    vm.dispose();
  });

  testWidgets('swiping a History card left on a phone shows Undo',
      (t) async {
    final d = FakeDeleter();
    await t.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: HistoryScreen(
        cameras: const [],
        onOpenTab: (_) {},
        repository: _Repo([mk('a', 10), mk('b', 20)]),
        deleter: d.call,
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byType(SessionHistoryCard), findsNWidgets(2));
    await t.drag(find.byType(SessionHistoryCard).first, const Offset(-600, 0));
    await t.pumpAndSettle();
    expect(find.byType(SessionHistoryCard), findsOneWidget);
    expect(find.text('Session deleted'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(find.byType(SessionHistoryCard), findsNWidgets(2));
    expect(d.calls, isEmpty);
  });

  testWidgets('no swipe-to-delete in the desktop layout', (t) async {
    debugWebsite = true;
    desktopShells.value++;
    addTearDown(() {
      debugWebsite = null;
      desktopShells.value--;
    });
    t.view.physicalSize = const Size(1440, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: DesktopShell(
        child: HistoryScreen(
          cameras: const [],
          onOpenTab: (_) {},
          repository: _Repo([mk('a', 10), mk('b', 20)]),
          deleter: FakeDeleter().call,
        ),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byType(SessionHistoryCard), findsNWidgets(2));
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('leaving History within 5 s still deletes the session',
      (t) async {
    final d = FakeDeleter();
    await t.pumpWidget(MaterialApp(
      theme: buildLightTheme(),
      home: HistoryScreen(
        cameras: const [],
        onOpenTab: (_) {},
        repository: _Repo([mk('a', 10), mk('b', 20)]),
        deleter: d.call,
      ),
    ));
    await t.pumpAndSettle();
    await t.drag(find.byType(SessionHistoryCard).first, const Offset(-600, 0));
    await t.pumpAndSettle();
    expect(d.calls, isEmpty);
    await t.pumpWidget(const MaterialApp(home: SizedBox())); // History gone
    expect(d.calls, ['a']);
    await t.pump(const Duration(seconds: 10));
    expect(d.calls, ['a']);
  });
}
