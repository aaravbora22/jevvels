import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart';
import 'package:jevvels/features/auth/presentation/pages/login_page.dart';
import 'package:jevvels/features/auth/presentation/pages/other_user_data.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/core/ui/ui.dart';

/// Emails a code, then asks for it together with a new password.
class ResetPasswordPage extends StatefulWidget {
  final String email;

  const ResetPasswordPage({super.key, this.email = ''});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  /// Supabase refuses a second email within a minute.
  static const _resendWait = 60;

  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  /// Where the code went, or null before it was sent.
  String? _sentTo;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _send() {
    if (_sentTo == null && !_formKey.currentState!.validate()) return;
    context
        .read<AuthBloc>()
        .add(AuthResetCodeRequested(_sentTo ?? _email.text.trim()));
  }

  void _codeSent(String email) {
    showJevMessage(context, 'Code sent. Check your spam folder too.');
    _timer?.cancel();
    setState(() {
      _sentTo = email;
      _wait = _resendWait;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  void _reset() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(AuthPasswordResetRequested(
        _sentTo!, _code.text.trim(), _password.text));
  }

  void _back() {
    context.read<AuthBloc>().add(AuthResetCancelled());
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        switch (state) {
          case AuthResetCodeSent():
            _codeSent(state.email);
          case AuthAuthenticated():
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const Dashboard()),
              (_) => false,
            );
          case AuthOtherUserData():
            askAboutOtherUserData(context, state.description);
          case AuthError():
            showJevMessage(context, state.message, error: true);
        }
      },
      builder: (context, state) {
        final busy = state is AuthLoading;
        return PopScope(
          canPop: false, // leave through _back
          child: Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        Icon(Icons.lock_reset,
                            size: 64, color: context.jevColors.accentText),
                        const SizedBox(height: 24),
                        Text('Reset Password',
                            style: context.jevText.pageTitle),
                        const SizedBox(height: 8),
                        Text(
                          sentTo == null
                              ? "We'll email you a code to set a new password."
                              : 'If $sentTo has an account, a code is on its '
                                  'way there.',
                          textAlign: TextAlign.center,
                          style: context.jevText.body,
                        ),
                        const SizedBox(height: 32),
                        if (sentTo == null)
                          JevTextField(
                            key: const ValueKey('email'),
                            label: 'Email',
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            hint: 'Enter your email',
                            validator: (value) =>
                                (value ?? '').trim().contains('@')
                                    ? null
                                    : 'Enter your email',
                          )
                        else ...[
                          JevTextField(
                            key: const ValueKey('code'),
                            label: 'Code',
                            controller: _code,
                            keyboardType: TextInputType.number,
                            hint: 'Enter the code from the email',
                          ),
                          const SizedBox(height: 16),
                          JevTextField(
                            key: const ValueKey('password'),
                            label: 'New Password',
                            isPassword: true,
                            controller: _password,
                            hint: 'At least 6 characters',
                            validator: (value) => (value ?? '').length < 6
                                ? 'Use at least 6 characters'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          JevTextField(
                            key: const ValueKey('confirm'),
                            label: 'Confirm Password',
                            isPassword: true,
                            controller: _confirm,
                            hint: 'Re-enter your new password',
                            validator: (value) => value == _password.text
                                ? null
                                : 'Passwords do not match',
                          ),
                        ],
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: JevButton(
                            label:
                                sentTo == null ? 'Send code' : 'Set password',
                            loading: busy,
                            onPressed: sentTo == null ? _send : _reset,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (sentTo != null)
                          TextButton(
                            onPressed: busy || _wait > 0 ? null : _send,
                            child: Text(_wait > 0
                                ? 'Send again in $_wait s'
                                : 'Send again'),
                          ),
                        TextButton(
                          onPressed: busy ? null : _back,
                          child: Text(
                            'Back to login',
                            style: context.jevText.bodyStrong
                                .copyWith(color: context.jevColors.accentText),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
