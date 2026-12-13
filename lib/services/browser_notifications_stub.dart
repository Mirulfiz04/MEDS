/// App builds: OS notifications go through flutter_local_notifications.
class BrowserNotifications {
  static bool get supported => false;
  static String get permission => 'denied';
  static Future<String> requestPermission() async => 'denied';
  static Future<void> show({
    required String title,
    required String body,
    required String tag,
    String? deepLink,
  }) async {}
  static void onOpen(void Function(String deepLink) handler) {}
  static Future<Map<String, dynamic>?> subscribe(
          String publicKey, String userId) async =>
      null;
  static Future<String?> unsubscribe() async => null;
}
