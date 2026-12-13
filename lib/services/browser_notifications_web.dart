import 'dart:js_interop';

import 'package:flutter/foundation.dart' show debugPrint;

@JS('Notification')
external JSAny? get _notificationClass;

@JS('Notification')
extension type _Notification._(JSObject _) implements JSObject {
  external factory _Notification(String title, _Options options);
  external static String get permission;
  external static JSPromise<JSString> requestPermission();
  external set onclick(JSFunction handler);
  external void close();
}

extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({String body, String tag, String icon});
}

@JS('window.focus')
external void _focusWindow();

/// The browser's Notification API: real OS notifications while the site is
/// open in a tab (there is no server push, so none arrive once it is closed).
class BrowserNotifications {
  static bool get supported => _notificationClass != null;

  /// 'granted', 'denied' or 'default' (not asked yet).
  static String get permission => supported ? _Notification.permission : 'denied';

  /// Shows the browser's prompt. Call it from a tap: browsers block or hide
  /// prompts that don't come from one.
  static Future<String> requestPermission() async {
    if (!supported) return 'denied';
    return (await _Notification.requestPermission().toDart).toDart;
  }

  static void show({
    required String title,
    required String body,
    required String tag,
    void Function()? onClick,
  }) {
    if (permission != 'granted') return;
    try {
      final n = _Notification(
          title, _Options(body: body, tag: tag, icon: 'icons/Icon-192.png'));
      n.onclick = (() {
        _focusWindow();
        n.close();
        onClick?.call();
      }).toJS;
    } catch (e) {
      // Chrome on Android only allows notifications from a service worker.
      debugPrint('Browser notification not shown: $e');
    }
  }
}
