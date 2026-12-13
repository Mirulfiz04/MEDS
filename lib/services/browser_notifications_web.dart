import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart' show debugPrint;

@JS('Notification')
extension type _Notification._(JSObject _) implements JSObject {
  external static String get permission;
  external static JSPromise<JSString> requestPermission();
}

/// web/meds_push.js: notifications through the push/sw.js service worker.
@JS('medsPush')
external _MedsPush? get _medsPush;

extension type _MedsPush._(JSObject _) implements JSObject {
  external bool get supported;
  external JSPromise<JSAny?> show(
      String title, String body, String tag, String? deepLink);
  external JSPromise<JSString?> subscribe(String publicKey, String userId);
  external JSPromise<JSString?> unsubscribe();
  external void onOpen(JSFunction handler);
}

/// The browser's notifications, shown by a service worker, so they also
/// arrive as server pushes while the site is closed (see WebPush).
class BrowserNotifications {
  static bool get supported => _medsPush?.supported ?? false;

  /// 'granted', 'denied' or 'default' (not asked yet).
  static String get permission => supported ? _Notification.permission : 'denied';

  /// Shows the browser's prompt. Call it from a tap: browsers block or hide
  /// prompts that don't come from one.
  static Future<String> requestPermission() async {
    if (!supported) return 'denied';
    return (await _Notification.requestPermission().toDart).toDart;
  }

  static Future<void> show({
    required String title,
    required String body,
    required String tag,
    String? deepLink,
  }) async {
    if (permission != 'granted') return;
    try {
      await _medsPush!.show(title, body, tag, deepLink).toDart;
    } catch (e) {
      debugPrint('Browser notification not shown: $e');
    }
  }

  /// [handler] gets the deep link of a notification clicked while the site
  /// is open (with the site closed, the click opens it on `?deeplink=`).
  static void onOpen(void Function(String deepLink) handler) {
    if (!supported) return;
    _medsPush!.onOpen(((JSString link) => handler(link.toDart)).toJS);
  }

  /// This browser's push subscription (`endpoint`, `keys.p256dh`,
  /// `keys.auth`) for [userId], or null without the Push API.
  static Future<Map<String, dynamic>?> subscribe(
      String publicKey, String userId) async {
    final json = await _medsPush!.subscribe(publicKey, userId).toDart;
    return json == null ? null : jsonDecode(json.toDart) as Map<String, dynamic>;
  }

  /// Ends this browser's push subscription; returns its endpoint, or null.
  static Future<String?> unsubscribe() async {
    if (!supported) return null;
    return (await _medsPush!.unsubscribe().toDart)?.toDart;
  }
}
