import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/authentication/domain/usecases/sign_in.dart';
import 'package:jevvels/authentication/domain/usecases/sign_out.dart';
import 'package:jevvels/authentication/domain/usecases/sign_up.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_event.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/powersync/local_account.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthBloc extends Bloc<AuthEvent, bloc_auth.AuthState> {
  final SignIn signIn;
  final SignUp signUp;
  final SignOut signOut;
  late final StreamSubscription<AuthState> _loginEvents;

  AuthBloc({required this.signIn, required this.signUp, required this.signOut})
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
        emit(bloc_auth.AuthError(e.toString()));
      }
    });

    on<AuthSignUpRequested>((event, emit) async {
      emit(bloc_auth.AuthLoading());
      try {
        await signUp(event.email, event.password);
        emit(await _openAccount());
      } catch (e) {
        emit(bloc_auth.AuthError(e.toString()));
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
    final user = Supabase.instance.client.auth.currentUser;
    final other = user == null ? null : await localAccount.open(user.id);
    return other == null
        ? bloc_auth.AuthAuthenticated()
        : bloc_auth.AuthOtherUserData(other.description);
  }

  @override
  Future<void> close() {
    _loginEvents.cancel();
    return super.close();
  }
}
