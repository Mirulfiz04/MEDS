import 'package:supabase_flutter/supabase_flutter.dart';

/// Saves readings; one that fails to reach the server is kept and sent again,
/// with its original time, after the next save or when the session ends.
class ReadingQueue {
  ReadingQueue(this._send, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final Future<void> Function(List<Map<String, dynamic>> rows) _send;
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
    try {
      await _send([row]);
    } catch (e) {
      if (!_refused(e)) {
        _pending.add({...row, 'created_at': at});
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
