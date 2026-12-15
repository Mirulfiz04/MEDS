import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meds_flutter_no_python/services/time_limit_client.dart';

TimeLimitClient _client(MockClientStreamHandler handler) => TimeLimitClient(
      inner: MockClient.streaming(handler),
      limit: const Duration(milliseconds: 20),
      slowLimit: const Duration(seconds: 2),
    );

http.StreamedResponse _ok() =>
    http.StreamedResponse(Stream.value(utf8.encode('ok')), 200);

final _rows = Uri.parse('http://localhost/rest/v1/profiles');

void main() {
  test('an answer in time comes through', () async {
    final res = await _client((_, __) async => _ok()).get(_rows);
    expect(res.body, 'ok');
  });

  test('no answer ends with an error, after one attempt', () async {
    var sent = 0;
    final client = _client((_, __) {
      sent++;
      return Completer<http.StreamedResponse>().future;
    });
    await expectLater(
        client.post(_rows, body: '{}'), throwsA(isA<TimeoutException>()));
    expect(sent, 1);
  });

  test('a body that stops arriving ends with an error', () async {
    final body = StreamController<List<int>>();
    final client =
        _client((_, __) async => http.StreamedResponse(body.stream, 200));
    await expectLater(client.get(_rows), throwsA(isA<TimeoutException>()));
  });

  test('functions get the longer limit', () async {
    final client = _client((_, __) => Future.delayed(
        const Duration(milliseconds: 100), _ok));
    final res = await client
        .post(Uri.parse('http://localhost/functions/v1/ai-proxy'));
    expect(res.body, 'ok');
  });
}
