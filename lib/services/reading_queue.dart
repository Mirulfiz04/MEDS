import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

typedef SendReadings = Future<void> Function(List<Map<String, dynamic>> rows);

/// Sends with [upsert], which ignores a reading already stored. A database
/// without supabase_setup_reading_ids.sql has no client_id, so from then on
/// (until the app restarts) rows go through [insert] without it.
SendReadings ignoringRepeats(
    {required SendReadings upsert, required SendReadings insert}) {
  var supported = true;
  return (rows) async {
    if (supported) {
      try {
        return await upsert(rows);
      } on PostgrestException catch (e) {
        // unknown column (database or API cache), or no unique index
        // (the message too: a code missed here would stop all saving)
        if (!const {'42703', 'PGRST204', '42P10'}.contains(e.code) &&
            !e.message.contains('client_id')) rethrow;
        supported = false;
      }
    }
    await insert([for (final row in rows) {...row}..remove('client_id')]);
  };
}

/// A random UUID (version 4).
String _newId() {
  final r = Random.secure();
  final b = List.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// Saves readings; one that fails to reach the server is kept and sent again,
/// with its original time, after the next save or when the session ends.
class ReadingQueue {
  ReadingQueue(this._send, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final SendReadings _send;
  final DateTime Function() _clock;

  // shortcut: kept in memory, so readings still waiting are lost if the app is
  // closed; store them on the device if that shows up in practice.
  static const cap = 720; // one hour at one reading every 5 s
  final List<Map<String, dynamic>> _pending = [];
  bool _flushing = false;

  int get pending => _pending.length;

  /// Sends [row]. Still throws when it fails, so callers can count it.
  Future<void> add(Map<String, dynamic> row) async {
    final at = _clock().toUtc().toIso8601String();
    // The same id goes with every resend, so a late first write is not doubled.
    final sent = {...row, 'client_id': _newId()};
    try {
      await _send([sent]);
    } catch (e) {
      if (!_refused(e)) {
        _pending.add({...sent, 'created_at': at});
        if (_pending.length > cap) _pending.removeAt(0);
      }
      rethrow;
    }
    await flush();
  }

  /// Sends what is waiting, in one request. Never throws.
  Future<void> flush() async {
    if (_flushing || _pending.isEmpty) return;
    _flushing = true;
    final batch = List.of(_pending);
    try {
      await _send(batch);
      _pending.removeWhere(batch.contains);
    } catch (e) {
      if (_refused(e)) _pending.removeWhere(batch.contains);
    } finally {
      _flushing = false;
    }
  }

  /// The database refused the data itself, so sending it again cannot work.
  static bool _refused(Object e) {
    if (e is! PostgrestException) return false;
    final code = e.code ?? '';
    return code.startsWith('22') || code.startsWith('23') || code == '42501';
  }
}
