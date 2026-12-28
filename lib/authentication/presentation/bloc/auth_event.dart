abstract class AuthEvent {}

class AuthSignInRequested extends AuthEvent {
  final String email;
  final String password;
  AuthSignInRequested(this.email, this.password);
}

class AuthSignUpRequested extends AuthEvent {
  final String email;
  final String password;
  AuthSignUpRequested(this.email, this.password);
}

class AuthSignOutRequested extends AuthEvent {}

/// The answer to [AuthOtherUserData]: delete that data, or don't log in.
class AuthOtherUserDataAnswered extends AuthEvent {
  final bool delete;
  AuthOtherUserDataAnswered({required this.delete});
}

/// Supabase ended the login.
class AuthSignedOutElsewhere extends AuthEvent {}
