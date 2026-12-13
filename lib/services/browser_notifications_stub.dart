/// App builds: OS notifications go through flutter_local_notifications.
class BrowserNotifications {
  static bool get supported => false;
  static String get permission => 'denied';
  static Future<String> requestPermission() async => 'denied';
  static void show({
    required String title,
    required String body,
    required String tag,
    void Function()? onClick,
  }) {}
}
