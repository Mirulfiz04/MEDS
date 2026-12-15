import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meds_flutter_no_python/services/admin_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Answers every request with [body]; nothing reaches a real server.
AdminService _service(Object body,
    {int status = 200, List<http.Request>? seen}) {
  return AdminService(SupabaseClient(
    'http://localhost',
    'test',
    httpClient: MockClient((req) async {
      seen?.add(req);
      return http.Response(jsonEncode(body), status,
          request: req, headers: {'content-type': 'application/json'});
    }),
  ));
}

void main() {
  test('a profile change that matches no row is an error', () async {
    final admin = _service(<Object>[]);
    await expectLater(admin.setUserRole('u', 'admin'), throwsException);
    await expectLater(admin.setUserStatus('u', 'blocked'), throwsException);
    await expectLater(admin.updateUser('u', name: 'n'), throwsException);
  });

  test('a profile change that returns the row succeeds', () async {
    await _service([
      {'id': 'u'}
    ]).setUserStatus('u', 'blocked');
  });

  test('a refused delete is reported and nothing else is removed', () async {
    final seen = <http.Request>[];
    final admin = _service({'message': 'not allowed', 'code': '42501'},
        status: 403, seen: seen);

    await expectLater(
        admin.deleteUser('u'), throwsA(isA<PostgrestException>()));
    expect(seen.single.url.path, '/rest/v1/rpc/admin_delete_user');
  });
}
