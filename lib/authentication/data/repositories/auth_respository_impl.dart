import 'package:jevvels/authentication/data/datasources/supabase_auth_datasource.dart';
import 'package:jevvels/authentication/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final SupabaseAuthDatasource datasource;

  AuthRepositoryImpl(this.datasource);

  @override
  Future<void> signIn(String email, String password) async {
    await datasource.signIn(email, password);
  }

  @override
  Future<void> signUp(String email, String password) async {
    await datasource.signUp(email, password);
  }

  @override
  Future<void> signOut() async {
    await datasource.signOut();
  }

  @override
  Future<void> sendResetCode(String email) => datasource.sendResetCode(email);

  @override
  Future<void> resetPassword(String email, String code, String newPassword) =>
      datasource.resetPassword(email, code, newPassword);

  @override
  Future<void> cancelReset() => datasource.cancelReset();
}
