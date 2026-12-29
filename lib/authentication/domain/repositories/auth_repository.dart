abstract class AuthRepository {
  Future<void> signIn(String email, String password);
  Future<void> signUp(String email, String password);
  Future<void> signOut();
  Future<void> sendResetCode(String email);
  Future<void> resetPassword(String email, String code, String newPassword);
  Future<void> cancelReset();
}
