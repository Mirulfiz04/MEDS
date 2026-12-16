import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/profile_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_drawer.dart';
import 'notifications_screen.dart';
import '../widgets/tab_top_bar.dart';
import '../viewmodels/profile_view_model.dart';
import '../widgets/profile_header_card.dart';
import '../widgets/profile_menu_item.dart';
import '../widgets/ui_kit.dart';
import 'about_app_screen.dart';
import 'appearance_screen.dart';
import 'connected_devices_screen.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'notification_settings_screen.dart';
import 'personal_information_screen.dart';
import 'privacy_security_screen.dart';
import '../widgets/meds_loader.dart';

const Color _accent = MedsColors.accent;

/// Asks before logging out; true only when the person confirms.
Future<bool> confirmLogout(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          Semantics(
            identifier: 'logout_confirm',
            child: FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: MedsColors.red),
              child: const Text('Log Out'),
            ),
          ),
        ],
      ),
    ) ??
    false;

/// The Profile tab: account header, settings menu and secure logout.
///
/// [repository] and [onSignOut] are injectable for testing; in the app they
/// default to the real Supabase-backed implementations.
class ProfileScreen extends StatefulWidget {
  final ProfileRepository? repository;
  final Future<void> Function()? onSignOut;
  final ValueChanged<int>? onOpenTab;

  const ProfileScreen(
      {super.key, this.repository, this.onSignOut, this.onOpenTab});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _vm =
      ProfileViewModel(repository: widget.repository ?? SupabaseProfileRepository());

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _push(Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => screen));

  Future<void> _logout() async {
    // Signing out flips the auth state; AuthGate swaps in the Login screen and
    // drops the protected navigation stack, so the back button can't return.
    if (await confirmLogout(context)) {
      final signOut = widget.onSignOut ?? () => AuthService().signOut();
      await signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Scaffold(
        drawer: AppNavDrawer(
          name: _vm.profile?.name,
          avatarUrl: _vm.profile?.avatarUrl,
          onOpenTab: (i) => widget.onOpenTab?.call(i),
          onNotifications: () => _push(const NotificationsScreen()),
          onSignOut: _logout,
        ),
        body: SafeArea(
          child: Column(children: [
            const TabTopBar(title: 'Profile', subtitle: 'Your account'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _vm.refresh,
                color: _accent,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Bottom space so Log Out scrolls clear of the docked Live button.
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 56),
                  children: _body(),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _body() {
    if (_vm.loading && _vm.profile == null) {
      return const [
        SizedBox(
          height: 320,
          child: Center(child: MedsLoader(color: _accent)),
        ),
      ];
    }

    final profile = _vm.profile;
    if (profile == null) {
      return [
        SizedBox(
          height: 320,
          child: EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Could not load your profile',
            message: 'Pull down to retry.',
            color: MedsColors.red,
            action: FilledButton.icon(
              onPressed: _vm.refresh,
              style: FilledButton.styleFrom(backgroundColor: _accent),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ),
        ),
      ];
    }

    return [
      ProfileHeaderCard(
        profile: profile,
        onEdit: () => _push(EditProfileScreen(vm: _vm)),
      ),
      const SizedBox(height: 16),
      ProfileMenuItem(
        icon: Icons.person_outline,
        title: 'Personal Information',
        onTap: () => _push(PersonalInformationScreen(vm: _vm)),
      ),
      ProfileMenuItem(
        icon: Icons.notifications_outlined,
        title: 'Notification Preferences',
        onTap: () => _push(const NotificationSettingsScreen()),
      ),
      ProfileMenuItem(
        icon: Icons.smartphone_outlined,
        title: 'Connected Devices',
        onTap: () => _push(const ConnectedDevicesScreen()),
      ),
      ProfileMenuItem(
        icon: Icons.shield_outlined,
        title: 'Privacy & Security',
        onTap: () => _push(const PrivacySecurityScreen()),
      ),
      ProfileMenuItem(
        icon: Icons.headset_mic_outlined,
        title: 'Help & Support',
        onTap: () => _push(const HelpSupportScreen()),
      ),
      ProfileMenuItem(
        icon: Icons.info_outline,
        title: 'About App',
        onTap: () => _push(const AboutAppScreen()),
      ),
      ProfileMenuItem(
        icon: Icons.palette_outlined,
        title: 'Appearance',
        onTap: () => _push(const AppearanceScreen()),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: Semantics(
          identifier: 'logout',
          child: FilledButton(
            onPressed: _logout,
            style: FilledButton.styleFrom(
              backgroundColor: MedsColors.red.withValues(alpha: 0.12),
              foregroundColor: MedsColors.red,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: const Text('Log Out',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ),
      ),
    ];
  }
}
