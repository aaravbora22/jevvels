import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart';
import 'package:jevvels/features/auth/presentation/pages/other_user_data.dart';
import 'package:jevvels/features/auth/presentation/pages/login_page.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:jevvels/core/ui/ui.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  void _signUp() {
  if (_passwordController.text != _confirmPasswordController.text) {
    showJevMessage(context, 'Passwords do not match', error: true);
    return; 
  }

  context.read<AuthBloc>().add(
        AuthSignUpRequested(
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
        if (state is AuthConfirmEmail) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => LoginPage(confirmEmail: state.email),
            ),
          );
        }
        if (state is AuthOtherUserData) {
          askAboutOtherUserData(context, state.description);
        }
        if (state is AuthError) {
          showJevMessage(
            context,
            'Sign Up failed: ${state.message}',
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
                    Icon(Icons.person_add_alt_1,
                        size: 64, color: context.jevColors.accentText),
                    const SizedBox(height: 24),
                    Text('Create Account', style: context.jevText.pageTitle),
                    const SizedBox(height: 8),
                    Text('Sign up to get started', style: context.jevText.body),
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
                      hint: 'Create a password',
                    ),
                    const SizedBox(height: 16.0),
                    JevTextField(
                      label: 'Confirm Password',
                      isPassword: true,
                      controller: _confirmPasswordController,
                      hint: 'Re-enter your password',
                    ),
                    const SizedBox(height: 16),
                    const SizedBox(height: 32.0),
                    SizedBox(
                      width: double.infinity,
                      child: BlocBuilder<AuthBloc, AuthState>(
                        builder: (context, state) {
                          return JevButton(
                            label: 'Sign Up',
                            loading: state is AuthLoading,
                            onPressed: _signUp,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24.0),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (context) => const LoginPage(),
                          ),
                        );
                      },
                      child: Text(
                        'Already have an account? Login',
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
