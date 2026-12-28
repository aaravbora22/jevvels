import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_event.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/authentication/data/datasources/supabase_auth_datasource.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/powersync/local_account.dart';
import 'package:jevvels/ui/ui.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:jevvels/new_entry/new_entry.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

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
  String profileImageUrl = '';
  final TextEditingController _usernameController = TextEditingController();

  // NEW:
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  bool _biometricEnabled = false;

  bool _deleting = false;
  bool _loggingOut = false;

  // Collaborators feature temporarily disabled.
  List<Map<String, String>> collaborators = [];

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
      final response = await functions.invoke('delete-account');

      // Optional: you can inspect response.data here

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

    _loadBiometricPreference();
  }

  Future<void> _loadBiometricPreference() async {
    final saved = await _secureStorage.read(key: 'biometric_enabled');
    setState(() {
      _biometricEnabled = saved == 'true';
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    // If turning OFF: just disable and save.
    if (!value) {
      setState(() {
        _biometricEnabled = false;
      });
      await _secureStorage.write(key: 'biometric_enabled', value: 'false');
      return;
    }

    // If turning ON: check device support first.
    final canCheckBiometrics = await _localAuth.canCheckBiometrics;
    final isDeviceSupported = await _localAuth.isDeviceSupported();

    if (!canCheckBiometrics || !isDeviceSupported) {
      showJevMessage(context, 'Biometric authentication not available on this device.', error: true);
      // Make sure switch goes back to OFF
      setState(() {
        _biometricEnabled = false;
      });
      return;
    }

    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Enable Face ID to quickly unlock Jevvels.',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: false,
          useErrorDialogs: true,
        ),
      );

      if (didAuthenticate) {
        setState(() {
          _biometricEnabled = true;
        });
        await _secureStorage.write(key: 'biometric_enabled', value: 'true');
      } else {
        setState(() {
          _biometricEnabled = false;
        });
      }
    } catch (e) {
      setState(() {
        _biometricEnabled = false;
      });
      showJevMessage(context, 'Could not enable biometrics: $e', error: true);
    }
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
      if (response.user != null) {
        setState(() {
          userName = newUsername;
        });
        showJevMessage(context, 'Username updated!');
      } else {
        showJevMessage(context, 'Failed to update username.', error: true);
      }
    } catch (e) {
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

  // void _changeRole(int index, String newRole) {
  //   setState(() {
  //     collaborators[index]['role'] = newRole;
  //   });
  // }

  // void _addCollaborator() {
  //   // Collaborator UI and logic temporarily disabled.
  //   // Re-enable by restoring the original implementation.
  // }

  // void _removeCollaborator(int index) {
  //   setState(() {
  //     collaborators.removeAt(index);
  //   });
  // }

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
              // Portfolio section
              Text('Appearance', style: context.jevText.heading),
              const SizedBox(height: 12),
              const JevThemeModePicker(),
              const SizedBox(height: 32),
              Text('Your Portfolio', style: context.jevText.heading),
              JevCard(
                outlined: false,
                margin: const EdgeInsets.symmetric(vertical: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Portfolio Name',
                        style: context.jevText.title
                            .copyWith(color: context.jevColors.accentText),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Owner: ${userName.isNotEmpty ? userName : 'No username'}',
                        style: context.jevText.body,
                      ),
                    ],
                  ),
                ),
              ),
              // Collaborators section temporarily disabled.
              /*
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Collaborators',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontFamily: 'Main Font',
                          fontSize: 24)),
                  ElevatedButton.icon(
                    onPressed: _addCollaborator,
                    icon: const Icon(Icons.person_add, color: Colors.white),
                    label: const Text('Add',
                        style: TextStyle(
                            color: Colors.white, fontFamily: 'Main Font')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFB99750),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Card(
                color: const Color(0xFF2C2B2B),
                child: Column(
                  children: [
                    for (int i = 0; i < collaborators.length; i++)
                      // Original collaborator list items commented out.
                  ],
                ),
              ),
              const SizedBox(height: 32),
              */
              // Security section
              const SizedBox(height: 20),
              Text('Security', style: context.jevText.heading),
              JevSwitchCard(
                icon: Icons.lock_outline,
                title: 'Biometric unlock',
                subtitle: 'Ask for Face ID on opening',
                value: _biometricEnabled,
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
