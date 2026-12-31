import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseAuthDatasource {
  final SupabaseClient _client = Supabase.instance.client;

// sign in method for authentication
  Future<AuthResponse> signIn(String email, String password) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

// sign up method for creating a new user
  Future<AuthResponse> signUp(String email, String password) async {
    final response =
        await _client.auth.signUp(email: email, password: password);
    // When emails must be confirmed, this is how Supabase reports a taken one
    if (response.session == null &&
        response.user?.identities?.isEmpty == true) {
      throw const AuthException('Already registered',
          code: 'user_already_exists');
    }
    return response;
  }

// sign out method to log out the user
  Future<void> signOut() async {
    await signOutOfSupabase();
  }

  /// Whose code was accepted while the new password is still to be set. A code
  /// works once, so another try with a better password must not send it again.
  String? _resetting;

  Future<void> sendResetCode(String email) =>
      _client.auth.resetPasswordForEmail(email);

  Future<void> resetPassword(
      String email, String code, String newPassword) async {
    if (_resetting != email) {
      await _client.auth
          .verifyOTP(email: email, token: code, type: OtpType.recovery);
      _resetting = email;
    }
    await _client.auth.updateUser(UserAttributes(password: newPassword));
    _resetting = null;
  }

  /// An accepted code logs in, so giving up after that logs out again.
  Future<void> cancelReset() async {
    if (_resetting == null) return;
    _resetting = null;
    await signOutOfSupabase();
  }
}

/// Ends the login on this phone, which also works without a connection.
Future<void> signOutOfSupabase() async {
  final auth = Supabase.instance.client.auth;
  try {
    await auth.signOut();
  } catch (_) {
    // The server couldn't be told, but this phone is logged out
    if (auth.currentSession != null) rethrow;
  }
}
