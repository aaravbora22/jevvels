import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/features/auth/presentation/pages/login_page.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/core/ui/ui.dart';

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
          return const Dashboard(); // under AppLockGate, if that is on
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
        const Dashboard(loggedIn: false),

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

