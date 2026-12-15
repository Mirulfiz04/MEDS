import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/friendly_error.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('network failures and timeouts are explained', () {
    for (final e in [
      Exception('ClientException: Failed to fetch, uri=http://localhost'),
      AuthRetryableFetchException(message: 'SocketException: refused'),
    ]) {
      expect(friendlyError(e), startsWith('No connection'));
    }
    expect(friendlyError(TimeoutException('x')), contains('too long'));
    expect(
        friendlyError(
            AuthRetryableFetchException(message: 'TimeoutException after 20s')),
        contains('too long'));
  });

  test('server messages are kept, internals are not shown', () {
    expect(friendlyError(const AuthException('Invalid login credentials')),
        'Invalid login credentials');
    expect(
        friendlyError(const PostgrestException(
            message: 'row-level security', code: '42501')),
        'You do not have permission to do that.');
    expect(friendlyError(Exception('Nothing was changed.')),
        'Nothing was changed.');
    expect(friendlyError(StateError('secret detail')),
        'Something went wrong. Try again.');
  });
}
