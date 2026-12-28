import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/authentication/presentation/pages/login_page.dart';
import 'package:jevvels/src/pages/dashboard.dart';
import 'package:jevvels/ui/ui.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, bloc_auth.AuthState>(
      // Only picks the first page. The login page and the listener in main()
      // move on from there; rebuilding would replace the login page mid-login.
      buildWhen: (_, __) => false,
      builder: (context, state) {
        if (state is bloc_auth.AuthAuthenticated) {
          // ✅ Logged in → go through biometric gate
          return const BiometricProtectedDashboard();
        } else {
          // The login ended by itself → ask for it again
          if (state is bloc_auth.AuthUnauthenticated && state.expired) {
            return const LoginPage(expired: true);
          }
          // ❌ Not logged in → show read-only dashboard
          return const PublicDashboard();
        }
      },
    );
  }
}

class PublicDashboard extends StatelessWidget {
  const PublicDashboard({super.key});

  Future<void> _showLoginDialog(BuildContext context) async {
    final login = await showJevConfirm(
      context,
      title: 'Login Required',
      message: 'Login to access your portfolio dashboard.',
      confirmLabel: 'Login',
      cancelLabel: 'Not Now',
    );
    if (!login || !context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 👀 Dashboard is fully visible
        const Dashboard(),

        // 🛡 Overlay that catches taps, but still allows scrolling
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => _showLoginDialog(context),
          ),
        ),
      ],
    );
  }
}


class BiometricProtectedDashboard extends StatefulWidget {
  const BiometricProtectedDashboard({super.key});

  @override
  State<BiometricProtectedDashboard> createState() =>
      _BiometricProtectedDashboardState();
}

class _BiometricProtectedDashboardState
    extends State<BiometricProtectedDashboard> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  bool _checking = true; // while we’re deciding what to do

  @override
  void initState() {
    super.initState();
    _runBiometricCheck();
  }

  Future<void> _runBiometricCheck() async {
    try {
      final enabled =
          await _secureStorage.read(key: 'biometric_enabled') == 'true';

      if (!enabled) {
        if (!mounted) return;
        setState(() {
          _checking = false; // no biometric → just show Dashboard
        });
        return;
      }

      final ok = await _localAuth.authenticate(
        localizedReason: 'Unlock Jevvels with Face ID',
        options: const AuthenticationOptions(
          biometricOnly: true,
          useErrorDialogs: true,
          stickyAuth: false,
        ),
      );

      if (!mounted) return;

      if (ok) {
        setState(() {
          _checking = false; // passed Face ID
        });
      } else {
        _requirePasswordLogin(); // failed or cancelled
      }
    } catch (e) {
      if (!mounted) return;
      // Fail closed: if the check can't run, require the password instead.
      debugPrint('Biometric check failed: $e');
      _requirePasswordLogin();
    }
  }

  void _requirePasswordLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return const Dashboard();
  }
}
