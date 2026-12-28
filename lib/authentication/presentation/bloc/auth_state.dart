abstract class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {}

class AuthUnauthenticated extends AuthState {
  /// The login ended by itself, so this phone still has the user's entries.
  final bool expired;
  AuthUnauthenticated({this.expired = false});
}

/// Logged in, but the phone holds another user's unsaved data.
class AuthOtherUserData extends AuthState {
  final String description;
  AuthOtherUserData(this.description);
}

class AuthError extends AuthState {
  final String message;
  AuthError(this.message);
}
