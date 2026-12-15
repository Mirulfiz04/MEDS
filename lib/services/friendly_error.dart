import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _offline =
    'No connection to the server. Check your internet and try again.';
const _slow = 'The server took too long to answer. Try again.';

/// A short message for the person using the app. The full error goes to the log.
String friendlyError(Object e) {
  debugPrint('$e');
  final text = e.toString();
  if (e is TimeoutException || text.contains('TimeoutException')) return _slow;
  // Sign-in wraps network failures in an AuthException, so this comes first.
  if (e is AuthRetryableFetchException ||
      text.contains('SocketException') ||
      text.contains('ClientException') ||
      text.contains('Failed host lookup')) {
    return _offline;
  }
  if (e is AuthException) return e.message;
  if (e is StorageException) return e.message;
  if (e is PostgrestException) {
    return e.code == '42501'
        ? 'You do not have permission to do that.'
        : e.message;
  }
  // Our own `throw Exception('...')` messages are written to be read.
  if (text.startsWith('Exception: ')) return text.substring(11);
  return 'Something went wrong. Try again.';
}
