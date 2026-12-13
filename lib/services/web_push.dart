import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'browser_notifications.dart';

/// Website server push: the account's notifications from its other devices
/// (a session finished in the Android app, its AI insight) show in this
/// browser even while the site is closed. The `web-push` Edge Function sends
/// them; it stays off until its keys are set (docs/WEB.md, "Server push").
class WebPush {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Signed in, and notifications allowed: saves this browser's subscription.
  static Future<void> enable() async {
    final user = _db.auth.currentUser;
    if (!kIsWeb || user == null || BrowserNotifications.permission != 'granted') {
      return;
    }
    try {
      final res = await _db.functions.invoke('web-push', method: HttpMethod.get);
      final key = (res.data as Map)['publicKey'] as String;
      final sub = await BrowserNotifications.subscribe(key, user.id);
      if (sub == null) return; // no Push API in this browser
      final keys = sub['keys'] as Map;
      await _db.from('push_subscriptions').upsert({
        'endpoint': sub['endpoint'],
        'user_id': user.id,
        'p256dh': keys['p256dh'],
        'auth': keys['auth'],
      });
    } catch (e) {
      // Function not deployed or its keys not set yet: the open site's own
      // notifications still show.
      debugPrint('Web push not enabled: $e');
    }
  }

  /// Before signing out: this browser stops getting this account's pushes.
  static Future<void> disable() async {
    if (!kIsWeb) return;
    try {
      final endpoint = await BrowserNotifications.unsubscribe();
      if (endpoint != null) {
        await _db.from('push_subscriptions').delete().eq('endpoint', endpoint);
      }
    } catch (e) {
      debugPrint('Web push not disabled: $e'); // the endpoint is dead anyway
    }
  }

  /// Signing out everywhere / deleting the account: no browser gets them.
  static Future<void> forgetAll(String userId) async {
    try {
      await _db.from('push_subscriptions').delete().eq('user_id', userId);
    } catch (_) {/* table not set up yet */}
  }
}
