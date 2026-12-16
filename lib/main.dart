import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/app_opening.dart';
import 'screens/auth_gate.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/session_readiness_screen.dart';
import 'services/local_notifications.dart';
import 'services/notification_prefs.dart';
import 'services/notification_router.dart';
import 'services/notification_service.dart';
import 'services/sensor_config.dart';
import 'services/supabase_service.dart';
import 'services/web_push.dart';
import 'services/auth_service.dart';
import 'widgets/desktop_sidebar.dart';
import 'theme/app_theme.dart';
import 'widgets/page_column.dart';
import 'widgets/tab_fade.dart';
import 'widgets/meds_bottom_bar.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The opening animation plays while startup runs.
  runApp(AppOpening(
    ready: _startUp(),
    // Signed out, the first page is the login, which has the logo to glide to.
    waitForLogo: () => Supabase.instance.client.auth.currentSession == null,
  ));
}

Future<Widget> _startUp() async {
  await SupabaseService.init();
  await themeController.load();
  await sensorConfig.load();
  await notificationPrefs.load();

  // Wire the notification system: backend persistence, OS push and settings
  // sync. These are injected here so the services stay decoupled/testable.
  notifications.repo = SupabaseService();
  notifications.push = LocalNotifications.show;
  notificationPrefs.onSync =
      (settings) => SupabaseService().saveNotificationSettings(settings);

  await LocalNotifications.init(onSelect: handleDeepLink);
  await LocalNotifications.requestPermission();

  // Another device or the server may have added notifications meanwhile.
  AppLifecycleListener(onResume: () {
    if (Supabase.instance.client.auth.currentUser != null) {
      notifications.loadFromRepo();
    }
  });

  // Load per-user notifications + synced settings on sign-in; clear on sign-out.
  Supabase.instance.client.auth.onAuthStateChange.listen((state) async {
    final signedIn = Supabase.instance.client.auth.currentUser != null;
    switch (state.event) {
      case AuthChangeEvent.signedIn:
      case AuthChangeEvent.initialSession:
        if (signedIn) {
          await notifications.loadFromRepo();
          if (kIsWeb) WebPush.enable(); // no-op until notifications are allowed
          try {
            await notificationPrefs
                .mergeFromServer(await SupabaseService().loadNotificationSettings());
          } catch (_) {/* offline — keep local prefs */}
        }
        break;
      case AuthChangeEvent.signedOut:
        notifications.reset();
        // Also expired sessions / other tabs: the browser stops getting pushes.
        if (kIsWeb) WebPush.disable();
        break;
      default:
        break;
    }
  });

  // On web this would ask for webcam access at startup; live sessions are app-only there.
  final cameras = kIsWeb ? <CameraDescription>[] : await availableCameras();

  // If the app was launched by tapping a notification (terminated state),
  // capture its deep link so we can route once the first frame is up.
  final launchDeepLink = await LocalNotifications.launchDeepLink();

  return MEDSApp(cameras: cameras, launchDeepLink: launchDeepLink);
}

class MEDSApp extends StatelessWidget {
  final List<CameraDescription> cameras;
  final String? launchDeepLink;

  const MEDSApp({super.key, required this.cameras, this.launchDeepLink});

  @override
  Widget build(BuildContext context) {
    if (launchDeepLink != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => handleDeepLink(launchDeepLink));
    }
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'MEDS',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: themeController.mode,
        builder: (context, child) => PageColumn(child: child!),
        home: AuthGate(cameras: cameras),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final List<CameraDescription> cameras;

  final Future<void> Function()? onSignOut;

  const MainShell({super.key, required this.cameras, this.onSignOut});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  // Page index: 0 Home · 1 History · 2 Insights · 3 Profile.
  int _index = 0;
  int _sessionsReloadToken = 0;
  // Keeps the tabs alive when a resize moves them beside or away from the sidebar.
  final _pagesKey = GlobalKey();

  void _count(int change) => WidgetsBinding.instance
      .addPostFrameCallback((_) => desktopShells.value += change);

  @override
  void initState() {
    super.initState();
    _count(1);
  }

  @override
  void dispose() {
    _count(-1);
    super.dispose();
  }

  Future<void> _startLive() async {
    final ran = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SessionReadinessScreen(
          cameras: widget.cameras,
          onOpenTab: (i) => setState(() => _index = i),
        ),
      ),
    );
    if (ran == true && mounted) {
      setState(() {
        _sessionsReloadToken++;
        _index = 1; // jump to History so the new session is visible
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Only the website ever gets this wide: PageColumn holds the rest at 480.
    final desktop = MediaQuery.sizeOf(context).width > kDesktopMinWidth;
    final pages = TabFade(
      key: _pagesKey,
      index: _index,
      child: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
            cameras: widget.cameras,
            onOpenTab: (i) => setState(() => _index = i),
            onSessionEnded: () => setState(() {
              _sessionsReloadToken++;
              _index = 1;
            }),
          ),
          ColumnBox(
            child: HistoryScreen(
              key: ValueKey(_sessionsReloadToken),
              cameras: widget.cameras,
              onOpenTab: (i) => setState(() => _index = i),
            ),
          ),
          ColumnBox(
            child: InsightsScreen(
              cameras: widget.cameras,
              onOpenTab: (i) => setState(() => _index = i),
            ),
          ),
          ColumnBox(
            child: ProfileScreen(onOpenTab: (i) => setState(() => _index = i)),
          ),
        ],
      ),
    );
    if (desktop) {
      return Scaffold(
        body: Row(
          children: [
            DesktopSidebar(
              index: _index,
              onSelect: (i) => setState(() => _index = i),
              onLive: _startLive,
              onSignOut: () async {
                if (!await confirmLogout(context)) return;
                await (widget.onSignOut ?? () => AuthService().signOut())();
              },
            ),
            Expanded(child: pages),
          ],
        ),
      );
    }
    return Scaffold(
      body: pages,
      floatingActionButton: SizedBox(
        width: 58,
        height: 58,
        child: Semantics(
          identifier: 'nav_live',
          child: FloatingActionButton(
            onPressed: _startLive,
            backgroundColor: medsNavAccent,
            foregroundColor: Colors.white,
            elevation: 3,
            shape: const CircleBorder(),
            tooltip: 'Start a live session',
            child: const Icon(Icons.center_focus_strong, size: 26),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: MedsBottomBar(
        index: _index,
        onSelect: (i) => setState(() => _index = i),
      ),
    );
  }
}
