import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart';
import 'package:jevvels/features/auth/presentation/pages/other_user_data.dart';
import 'package:jevvels/features/auth/presentation/pages/reset_password_page.dart';
import 'package:jevvels/features/auth/presentation/pages/sign_up_page.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/core/ui/ui.dart';

class LoginPage extends StatefulWidget {
  /// Explains that the login ended by itself and nothing was lost.
  final bool expired;

  /// The email of a new account that must be confirmed before logging in.
  final String? confirmEmail;

  const LoginPage({super.key, this.expired = false, this.confirmEmail});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _emailController =
      TextEditingController(text: widget.confirmEmail);
  final _passwordController = TextEditingController();

  void _login() {
    context.read<AuthBloc>().add(
          AuthSignInRequested(
              _emailController.text.trim(), _passwordController.text),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          // Also removes the logged-out home screen underneath
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const Dashboard()),
            (_) => false,
          );
        }
        if (state is AuthOtherUserData) {
          askAboutOtherUserData(context, state.description);
        }
        if (state is AuthError) {
          showJevMessage(
            context,
            'Login failed: ${state.message}',
            error: true,
          );
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline,
                        size: 64, color: context.jevColors.accentText),
                    const SizedBox(height: 24),
                    Text('Welcome Back', style: context.jevText.pageTitle),
                    const SizedBox(height: 8),
                    Text(
                      switch (widget.confirmEmail) {
                        final email? => 'Account created. Open the link we '
                            'sent to $email, then log in here.',
                        _ when widget.expired =>
                          'Please log in again. The entries on this phone '
                              'have been kept.',
                        _ => 'Login to your account',
                      },
                      textAlign: TextAlign.center,
                      style: context.jevText.body,
                    ),
                    const SizedBox(height: 32),
                    JevTextField(
                      label: 'Email',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      hint: 'Enter your email',
                    ),
                    const SizedBox(height: 16.0),
                    JevTextField(
                      label: 'Password',
                      isPassword: true,
                      controller: _passwordController,
                      keyboardType: TextInputType.visiblePassword,
                      hint: 'Enter your password',
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => ResetPasswordPage(
                                email: _emailController.text.trim()),
                          ),
                        ),
                        child: Text(
                          'Forgot password?',
                          style: context.jevText.small
                              .copyWith(color: context.jevColors.accentText),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16.0),
                    SizedBox(
                      width: double.infinity,
                      child: BlocBuilder<AuthBloc, AuthState>(
                        builder: (context, state) {
                          return JevButton(
                            label: 'Enter Jevvels..',
                            loading: state is AuthLoading,
                            onPressed: _login,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24.0),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const SignUpPage(),
                          ),
                        );
                      },
                      child: Text(
                        'Don\'t have an account? Sign Up',
                        style: context.jevText.bodyStrong
                            .copyWith(color: context.jevColors.accentText),
                      ),
                    ),
                    const SizedBox(height: 16.0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
