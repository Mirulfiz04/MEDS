import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/session_analytics.dart';
import 'package:meds_flutter_no_python/screens/auth/register_screen.dart';
import 'package:meds_flutter_no_python/services/session_repository.dart';
import 'package:meds_flutter_no_python/viewmodels/history_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'live_session_test.dart' show make;

void main() {
  // RegisterScreen needs a Supabase client; this one never touches the network.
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

  test('a session with no readings claims no stress level or state (#80)', () {
    expect(SessionAnalytics.from(const []).stressIndicator, '—');
    final saved = make().buildAggregates();
    expect(saved.dominantEmotion, '—');
    expect(saved.finalState, '—');
  });

  test('Clear filters is only offered when it can change something (#81)', () {
    final vm = HistoryViewModel(repository: SampleSessionRepository());
    expect(vm.canClearFilters, isFalse); // the date range alone

    vm.setSearch('x');
    expect(vm.canClearFilters, isTrue);
    vm.clearFilters();
    expect(vm.canClearFilters, isFalse);

    vm.setFilters(const HistoryFilters(emotion: 'Happy'));
    expect(vm.canClearFilters, isTrue);
  });

  testWidgets('Create Account scrolls to the first invalid field (#79)',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
    await tester.pump(const Duration(seconds: 1));

    final button = find.text('Create Account');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    final name = find.text('Full name or display name');
    expect(tester.getRect(name).bottom, lessThan(0)); // scrolled off the top

    await tester.tap(button);
    await tester.pumpAndSettle();

    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(find.text('Enter your name')).top,
        inInclusiveRange(0, screen));
  });
}
