import 'account_security_page.dart';
import '../../../core/notifications/notification_service.dart';
import 'archive_page.dart';
import 'privacy_page.dart';
import 'device_security_tile.dart';
import 'personalization.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/backup_service.dart';

import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/widgets/gradient_avatar.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../bloc/settings_cubit.dart';
import '../bloc/settings_state.dart';
import '../bloc/theme_cubit.dart';
import 'theme_page.dart';

/// Settings — professional startup-grade preferences screen.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _version = '…';
  bool _backingUp = false;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform()
        .then((info) {
          if (mounted)
            setState(() => _version = '${info.version} (${info.buildNumber})');
        })
        .catchError((Object _) {});
    context.read<SettingsCubit>().loadProfile();
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LedgerTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Sign out?', style: LedgerTheme.displaySerif(22)),
        content: Text(
          'Sign in again to access your data.',
          style: LedgerTheme.bodyMedium.copyWith(color: LedgerTheme.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            style: FilledButton.styleFrom(
              backgroundColor: LedgerTheme.expense,
              foregroundColor: LedgerTheme.onAccent,
            ),
            child: Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      // AuthBloc unregisters the push token (while still authed), signs out,
      // and AuthGate routes back to the login page.
      context.read<AuthBloc>().add(const AuthLogoutRequested());
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LedgerTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Change password', style: LedgerTheme.displaySerif(22)),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: oldCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password (at least 8 characters)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.length < 8)
                    ? 'At least 8 characters'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == true && mounted) {
      final ok = await context.read<SettingsCubit>().changePassword(
        oldCtrl.text,
        newCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Password changed'
                : 'Check your current password and try again',
            style: TextStyle(color: LedgerTheme.onAccent),
          ),
          backgroundColor: ok ? LedgerTheme.income : LedgerTheme.expense,
        ),
      );
    }
    oldCtrl.dispose();
    newCtrl.dispose();
  }

  void _showHelp() {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LedgerTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Help', style: LedgerTheme.displaySerif(22)),
        content: Text(
          'Need help?\n\n'
          '• Chat with Cuan in Assistant to record transactions.\n'
          '• Set monthly limits in Budgets to track spending.\n'
          '• Contact support@cuan.app',
          style: LedgerTheme.bodyMedium.copyWith(
            color: LedgerTheme.muted,
            height: 1.5,
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c), child: Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final choice = context.watch<ThemeCubit>().state;
    final isDark = choice.dark;
    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      appBar: AppBar(
        title: Text('Settings', style: LedgerTheme.displaySerif(26)),
        centerTitle: true,
      ),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              // Profile card — brand hero gradient, no glow.
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LedgerTheme.heroGradient,
                  borderRadius: BorderRadius.circular(LedgerTheme.radiusCard),
                  border: Border.all(
                    color: LedgerTheme.heroCaption.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: LedgerTheme.onHero.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          state.userName.isNotEmpty
                              ? state.userName[0].toUpperCase()
                              : 'C',
                          style: TextStyle(
                            color: LedgerTheme.onHero,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.loading
                                ? 'Loading…'
                                : state.userName.isEmpty
                                ? 'Cuan user'
                                : state.userName,
                            style: TextStyle(
                              color: LedgerTheme.onHero,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.userEmail,
                            style: TextStyle(
                              color: LedgerTheme.heroCaption,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _sectionTitle('Appearance'),
              SwitchListTile(
                title: const Text('Use system theme'),
                value: context.watch<ThemeCubit>().automatic,
                onChanged: (v) async {
                  await context.read<ThemeCubit>().followSystem(v);
                  if (mounted) setState(() {});
                },
              ),
              _tile(
                icon: isDark
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                title: 'Dark mode',
                subtitle: isDark ? 'Enabled' : 'Off (light mode)',
                trailing: Switch(
                  value: isDark,
                  activeThumbColor: LedgerTheme.onAccent,
                  activeTrackColor: LedgerTheme.accent,
                  onChanged: context.watch<ThemeCubit>().automatic
                      ? null
                      : (_) => context.read<ThemeCubit>().toggle(),
                ),
              ),
              _tile(
                icon: Icons.palette_outlined,
                title: 'Theme color',
                subtitle: themeName(choice.seed),
                trailing: Icon(Icons.chevron_right, color: LedgerTheme.muted),
                onTap: () => openThemePage(context),
              ),
              const SizedBox(height: 16),
              _tile(
                icon: Icons.tune,
                title: 'Personalization',
                subtitle: 'Cards, navigation, charts & widgets',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PersonalizationPage(),
                  ),
                ),
              ),
              _sectionTitle('Notifications'),
              _tile(
                icon: Icons.notifications_outlined,
                title: 'Push notifications',
                subtitle: !notifications.configured
                    ? 'Notification service unavailable.'
                    : state.notificationsEnabled && !notifications.registered
                    ? 'Not connected. Check permissions and your connection.'
                    : 'Budget updates and transaction reminders',
                trailing: Switch(
                  value: notifications.configured && state.notificationsEnabled,
                  activeThumbColor: LedgerTheme.onAccent,
                  activeTrackColor: LedgerTheme.accent,
                  onChanged: notifications.configured
                      ? context.read<SettingsCubit>().toggleNotifications
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              _sectionTitle('Security'),
              _tile(
                icon: Icons.manage_accounts_outlined,
                title: 'Account security',
                subtitle: 'Devices, two-step verification & account deletion',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AccountSecurityPage(),
                  ),
                ),
              ),
              const DeviceSecurityTile(),
              if (state.biometricAvailable)
                _tile(
                  icon: Icons.fingerprint_outlined,
                  title: 'Biometric lock',
                  subtitle: 'Unlock with fingerprint or face recognition',
                  trailing: Switch(
                    value: state.biometricEnabled,
                    activeThumbColor: LedgerTheme.onAccent,
                    activeTrackColor: LedgerTheme.accent,
                    onChanged: (v) async {
                      final ok = await context
                          .read<SettingsCubit>()
                          .toggleBiometric(v);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Biometric verification failed',
                              style: TextStyle(color: LedgerTheme.onAccent),
                            ),
                            backgroundColor: LedgerTheme.expense,
                          ),
                        );
                      }
                    },
                  ),
                ),
              _tile(
                icon: Icons.lock_outline,
                title: 'Change password',
                subtitle: 'Update your account password',
                onTap: _changePassword,
              ),
              const SizedBox(height: 12),
              _tile(
                icon: Icons.backup_outlined,
                title: 'Back up data',
                subtitle: 'Export data as unencrypted JSON',
                trailing: _backingUp
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: LedgerTheme.accent,
                        ),
                      )
                    : null,
                onTap: () => _backupData(context),
              ),
              const SizedBox(height: 16),
              _tile(
                icon: Icons.enhanced_encryption_outlined,
                title: 'Backup & recovery',
                subtitle: 'Protect with a password or import transactions',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ArchivePage()),
                ),
              ),
              _sectionTitle('About'),
              _tile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy policy',
                subtitle: 'Data, permissions, and deletion',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrivacyPage()),
                ),
              ),
              _tile(
                icon: Icons.info_outline,
                title: 'About Cuan',
                subtitle: 'Version $_version',
                onTap: () => _showAbout(context),
              ),
              _tile(
                icon: Icons.help_outline,
                title: 'Help',
                subtitle: 'Help and contact',
                onTap: _showHelp,
              ),
              const SizedBox(height: 24),
              // Logout — destructive, full width.
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: Icon(Icons.logout, color: LedgerTheme.expense),
                  label: Text(
                    'Sign out',
                    style: TextStyle(
                      color: LedgerTheme.expense,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: LedgerTheme.expense.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
    padding: EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      t.toUpperCase(),
      style: LedgerTheme.caption.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    ),
  );

  Widget _tile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: LedgerTheme.surface,
        borderRadius: BorderRadius.circular(LedgerTheme.radiusTile),
        border: Border.all(color: LedgerTheme.border),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: GradientAvatar.solid(
          icon: icon,
          iconColor: LedgerTheme.accent,
          size: 42,
          iconSize: 21,
          radius: LedgerTheme.radiusAvatar,
        ),
        title: Text(
          title,
          style: LedgerTheme.bodyMedium.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle, style: LedgerTheme.caption),
        trailing:
            trailing ??
            (onTap != null
                ? Icon(Icons.chevron_right, color: LedgerTheme.muted)
                : null),
      ),
    );
  }

  Future<void> _backupData(BuildContext context) async {
    if (_backingUp) return;
    final allowed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Export financial data?'),
        content: const Text(
          'This JSON file is unencrypted. Share only with trusted recipients. Save a copy before the temporary file is removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (allowed != true || !context.mounted) return;
    setState(() => _backingUp = true);
    try {
      final result = await BackupService().backup();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sharing options opened for ${result.fileName}'),
          duration: const Duration(seconds: 5),
        ),
      );
    } on BackupException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message,
            style: TextStyle(color: LedgerTheme.onAccent),
          ),
          backgroundColor: LedgerTheme.expense,
        ),
      );
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  void _showAbout(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: LedgerTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: LedgerTheme.accent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Text(
                  'C',
                  style: LedgerTheme.displaySerif(
                    36,
                    color: LedgerTheme.onAccent,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Cuan',
              style: LedgerTheme.headlineMedium.copyWith(fontSize: 22),
            ),
            Text(
              'Version $_version',
              style: LedgerTheme.caption.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Text(
              'Track income and spending with AI.\nYour money stays yours.',
              textAlign: TextAlign.center,
              style: LedgerTheme.bodyMedium.copyWith(
                color: LedgerTheme.muted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Text('© 2026 Cuan', style: LedgerTheme.caption),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LedgerTheme.accent,
              foregroundColor: LedgerTheme.onAccent,
            ),
            onPressed: () {
              Navigator.pop(context);
              showLicensePage(
                context: context,
                applicationName: 'Cuan',
                applicationVersion: _version,
                applicationLegalese: '© 2026 Cuan',
              );
            },
            child: const Text('Licenses'),
          ),
        ],
      ),
    );
  }
}
