import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/domain/usecases/reset_password.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_in.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_out.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_up.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/core/database/local_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthBloc extends Bloc<AuthEvent, bloc_auth.AuthState> {
  final SignIn signIn;
  final SignUp signUp;
  final SignOut signOut;
  final ResetPassword resetPassword;
  late final StreamSubscription<AuthState> _loginEvents;

  AuthBloc({
    required this.signIn,
    required this.signUp,
    required this.signOut,
    required this.resetPassword,
  })
      : super(
          Supabase.instance.client.auth.currentSession != null
              ? bloc_auth.AuthAuthenticated()
              : bloc_auth.AuthUnauthenticated(
                  expired: localAccount.owner != null),
        ) {
    _loginEvents = Supabase.instance.client.auth.onAuthStateChange.listen(
      (data) {
        if (data.event == AuthChangeEvent.signedOut) {
          add(AuthSignedOutElsewhere());
        }
      },
      onError: (_) {}, // reported in main()
    );

    on<AuthSignedOutElsewhere>((event, emit) {
      // In these states the user is logging in or out themselves
      if (state is bloc_auth.AuthLoading ||
          state is bloc_auth.AuthUnauthenticated ||
          state is bloc_auth.AuthConfirmEmail ||
          state is bloc_auth.AuthOtherUserData) {
        return;
      }
      if (Supabase.instance.client.auth.currentSession != null) return;
      emit(bloc_auth.AuthUnauthenticated(expired: localAccount.owner != null));
    });

    on<AuthOtherUserDataAnswered>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        final user = Supabase.instance.client.auth.currentUser;
        if (event.delete && user != null) {
          await localAccount.open(user.id, discardOther: true);
          emit(bloc_auth.AuthAuthenticated());
        } else {
          await signOut();
          emit(bloc_auth.AuthUnauthenticated(expired: true));
        }
      } catch (e) {
        emit(bloc_auth.AuthError(e.toString()));
      }
    });

    on<AuthSignInRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await signIn(event.email, event.password);
        emit(await _openAccount());
      } catch (e) {
        emit(bloc_auth.AuthError(_loginProblem(e)));
      }
    });

    on<AuthSignUpRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await signUp(event.email, event.password);
        emit(Supabase.instance.client.auth.currentSession == null
            ? bloc_auth.AuthConfirmEmail(event.email)
            : await _openAccount());
      } catch (e) {
        emit(bloc_auth.AuthError(_loginProblem(e)));
      }
    });

    on<AuthResetCodeRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await resetPassword.sendCode(event.email);
        emit(bloc_auth.AuthResetCodeSent(event.email));
      } catch (e) {
        emit(bloc_auth.AuthError(_resetProblem(e)));
      }
    });

    on<AuthPasswordResetRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await resetPassword(event.email, event.code, event.newPassword);
        emit(await _openAccount());
      } catch (e) {
        emit(bloc_auth.AuthError(_resetProblem(e)));
      }
    });

    on<AuthResetCancelled>((event, emit) async {
      try {
        await resetPassword.cancel();
      } catch (e) {
        debugPrint('Could not cancel the password reset: $e');
      }
    });

    on<AuthSignOutRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await signOut();
        // Only now, so a failed logout deletes nothing
        await localAccount.clear();
        emit(bloc_auth.AuthUnauthenticated());
      } catch (e) {
        emit(bloc_auth.AuthError(e.toString()));
      }
    });
  }

  Future<bloc_auth.AuthState> _openAccount() async {
    final user = Supabase.instance.client.auth.currentSession?.user;
    if (user == null) throw StateError('Not logged in');
    final other = await localAccount.open(user.id);
    return other == null
        ? bloc_auth.AuthAuthenticated()
        : bloc_auth.AuthOtherUserData(other.description);
  }

  static String _loginProblem(Object e) => switch (e) {
        AuthRetryableFetchException() =>
          'No connection. Check your internet and try again.',
        AuthException(code: 'invalid_credentials') =>
          'Wrong email or password.',
        AuthException(code: 'email_not_confirmed') =>
          'Confirm your email first, with the link we sent you.',
        AuthException(code: 'user_already_exists' || 'email_exists') =>
          'This email already has an account. Log in instead.',
        AuthException(statusCode: '429') =>
          'Too many tries. Wait a while, then try again.',
        AuthException() => e.message,
        _ => 'Something went wrong. Try again.',
      };

  static String _resetProblem(Object e) => switch (e) {
        AuthRetryableFetchException() =>
          'No connection. Check your internet and try again.',
        AuthException(code: 'otp_expired') =>
          'That code is wrong or has expired. Check it, or send a new one.',
        AuthException(code: 'same_password') =>
          'That is your current password. Choose a different one.',
        AuthException(statusCode: '429') =>
          'Too many tries. Wait a while, then try again.',
        AuthException() => e.message,
        _ => 'Something went wrong. Try again.',
      };

  @override
  Future<void> close() {
    _loginEvents.cancel();
    return super.close();
  }
}
