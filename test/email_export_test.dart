import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meds_flutter_no_python/services/data_export_service.dart';
import 'package:meds_flutter_no_python/widgets/email_export_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _refusal = 'You can only send exports to your own account email.';

void main() {
  Map<String, dynamic>? sent;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      httpClient: MockClient((req) async {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'error': _refusal}), 403,
            headers: {'content-type': 'application/json'});
      }),
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    // A made-up signed-in session; nothing here reaches a real server.
    await Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token': 'test',
      'token_type': 'bearer',
      'refresh_token': 'test',
      'expires_at': 4102444800,
      'user': {
        'id': 'u',
        'aud': 'authenticated',
        'email': 'me@example.com',
        'app_metadata': {},
        'user_metadata': {},
        'created_at': '2026-01-01T00:00:00Z',
      },
    }));
  });

  testWidgets('email export goes to the account address only', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showEmailExportSheet(
              context,
              title: 'Export',
              subject: 'Subject',
              myEmail: 'me@example.com',
              builder: ({required includeCsv, required includePdf}) async => [
                ExportFile(
                    filename: 'meds.csv',
                    mimeType: 'text/csv',
                    bytes: utf8.encode('a')),
              ],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.text('me@example.com'), findsOneWidget);

    // The functions client encodes JSON on another isolate: needs real time.
    await tester.runAsync(() async {
      await tester.tap(find.text('Send email'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();

    expect(sent!.keys, unorderedEquals(['to', 'attachments']));
    expect(sent!['to'], 'me@example.com');
    expect(find.text(_refusal), findsOneWidget);
  });
}
