import 'package:jevvels/authentication/domain/repositories/auth_repository.dart';

class ResetPassword {
  final AuthRepository repository;

  ResetPassword(this.repository);

  /// Emails a code to [email], if it has an account.
  Future<void> sendCode(String email) => repository.sendResetCode(email);

  /// Sets a new password and logs in.
  Future<void> call(String email, String code, String newPassword) =>
      repository.resetPassword(email, code, newPassword);

  /// Call when the user gives up, in case the code was already used.
  Future<void> cancel() => repository.cancelReset();
}
