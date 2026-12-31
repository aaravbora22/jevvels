import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/features/auth/data/datasources/supabase_auth_datasource.dart';
import 'package:jevvels/features/entries/data/photo_uploads.dart';
import 'package:jevvels/core/database/local_account.dart';
import 'package:jevvels/features/app_lock/app_lock.dart';
import 'package:jevvels/core/ui/ui.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/features/entries/pages/new_entry_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Settings extends StatefulWidget {
  const Settings({
    super.key,
  });

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  String userEmail = '';
  String userName = '';
  final TextEditingController _usernameController = TextEditingController();

  bool _deleting = false;
  bool _loggingOut = false;

  Future<void> _confirmDeleteAccount() async {
    final confirm = await showJevConfirm(
      context,
      title: 'Delete Account?',
      message:
          'This will permanently delete your Jevvels account and all portfolio entries linked to it. This action cannot be undone.',
      confirmLabel: 'Delete permanently',
      danger: true,
    );

    if (confirm) {
      await _deleteAccount();
    }
  }

  Future<void> _deleteAccount() async {
    if (_deleting) return;

    setState(() {
      _deleting = true;
    });

    try {
      final functions = Supabase.instance.client.functions;

      // Call Edge Function instead of direct RPC
      await functions.invoke('delete-account');

      // The account is gone, so its data goes too. Being signed out then
      // leads to the login page.
      await localAccount.clear();
      await signOutOfSupabase();
    } catch (e) {
      if (!mounted) return;
      showJevMessage(context, 'Failed to delete account: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    userEmail = user?.email ?? '';
    if (user != null &&
        user.userMetadata != null &&
        user.userMetadata!['username'] != null) {
      userName = user.userMetadata!['username'] as String;
    } else {
      userName = '';
    }
    _usernameController.text = userName;
  }

  Future<void> _toggleBiometric(bool on) async {
    var problem = 'Face ID is not available on this device.';
    var ok = false;
    try {
      ok = await AppLock.instance.setEnabled(on);
      problem = 'Face ID did not work. Try again.';
    } catch (e) {
      debugPrint('Could not change the Face ID setting: $e');
    }
    if (!mounted) return;
    setState(() {}); // the switch shows what was saved
    if (!ok) showJevMessage(context, problem, error: true);
  }

  void _saveUsername() async {
    final newUsername = _usernameController.text.trim();
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final response = await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          data: {
            'username': newUsername,
            'display_name': newUsername,
          },
        ),
      );
      if (!mounted) return;
      if (response.user != null) {
        setState(() {
          userName = newUsername;
        });
        showJevMessage(context, 'Username updated!');
      } else {
        showJevMessage(context, 'Failed to update username.', error: true);
      }
    } catch (e) {
      if (!mounted) return;
      showJevMessage(context, 'Failed to update username: $e', error: true);
    }
  }

  Future<void> logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      final left = await localAccount.finishUploads(
        retryPhotos: photoUploads.retryNow,
      );
      if (!mounted) return;

      if (!left.isEmpty) {
        final confirm = await showJevConfirm(
          context,
          icon: Icons.warning_amber,
          title: 'Not saved online',
          message: 'You have ${left.description} saved only on this phone. '
              'Logging out now will delete that for good.\n\n'
              '${left.canUpload ? 'To keep it, stay logged in and connect to '
                  'the internet.' : 'To keep it, stay logged in and review it '
                  'on the Home page.'}',
          confirmLabel: 'Log out anyway',
          cancelLabel: 'Stay logged in',
          danger: true,
        );
        if (!confirm || !mounted) return;
      }
      context.read<AuthBloc>().add(AuthSignOutRequested());
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, bloc_auth.AuthState>(
      listener: (context, state) {
        if (state is bloc_auth.AuthError) {
          showJevMessage(context, 'Logout failed: ${state.message}', error: true);
        }
      },
      child: Scaffold(
        bottomNavigationBar: JevNavBar(
          current: JevTab.settings,
          onSelected: (tab) => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => tab == JevTab.addEntry
                  ? const JewelryFormPage()
                  : const Dashboard(),
            ),
          ),
        ),
        appBar: AppBar(title: const Text('Settings')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile section
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: context.jevColors.accent,
                      child: Icon(Icons.person,
                          size: 40, color: context.jevColors.onAccent),
                    ),
                    const SizedBox(height: 12),
                    Text(userName.isNotEmpty ? userName : 'No username',
                        style: context.jevText.heading),
                    const SizedBox(height: 4),
                    Text(
                      userEmail,
                      style: context.jevText.small
                          .copyWith(color: context.jevColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Username section
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: JevTextField(
                      label: 'Username',
                      controller: _usernameController,
                      hint: 'Enter username',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save),
                    onPressed: _saveUsername,
                  ),
                ],
              ),
              const SizedBox(height: 32),
              // Appearance section
              Text('Appearance', style: context.jevText.heading),
              const SizedBox(height: 12),
              const JevThemeModePicker(),
              const SizedBox(height: 32),
              // Security section
              Text('Security', style: context.jevText.heading),
              JevSwitchCard(
                icon: Icons.lock_outline,
                title: 'Biometric unlock',
                subtitle: 'Ask for Face ID on opening or coming back',
                value: AppLock.instance.enabled,
                onChanged: _toggleBiometric, // asks for Face ID
              ),
              const SizedBox(height: 20),
              // Logout button
              Center(
                child: BlocBuilder<AuthBloc, bloc_auth.AuthState>(
                  builder: (context, state) {
                    return JevButton(
                      label: 'Logout',
                      icon: Icons.logout,
                      kind: JevButtonKind.danger,
                      loading:
                          _loggingOut || state is bloc_auth.AuthLoading,
                      onPressed: logout,
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: JevButton(
                  label: 'Delete account',
                  icon: Icons.delete_forever,
                  kind: JevButtonKind.dangerOutlined,
                  loading: _deleting,
                  onPressed: _confirmDeleteAccount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
