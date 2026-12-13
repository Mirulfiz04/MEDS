// The browser's Notification API for the website; does nothing in the app.
export 'browser_notifications_stub.dart'
    if (dart.library.js_interop) 'browser_notifications_web.dart';
