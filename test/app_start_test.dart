import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/auth/domain/repositories/auth_repository.dart';
import 'package:jevvels/features/auth/domain/usecases/reset_password.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_in.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_out.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_up.dart';
import 'package:jevvels/features/auth/presentation/pages/login_page.dart';
import 'package:jevvels/main.dart';
import 'package:jevvels/core/database/local_account.dart';
import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/config/server.dart';
import 'package:jevvels/features/dashboard/pages/dashboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/test_database.dart';

/// Refuses every login, and remembers who tried.
class _FakeAuth implements AuthRepository {
  final attempts = <String>[];

  @override
  Future<void> signIn(String email, String password) async {
    attempts.add(email);
    throw Exception('wrong password');
  }

  @override
  Future<void> signUp(String email, String password) async =>
      attempts.add('sign up $email'); // made, but not logged in

  @override
  Future<void> signOut() async {}

  @override
  Future<void> sendResetCode(String email) async => attempts.add('send $email');

  @override
  Future<void> resetPassword(
      String email, String code, String newPassword) async {
    attempts.add('reset $email $code $newPassword');
    throw const AuthException('expired', code: 'otp_expired');
  }

  @override
  Future<void> cancelReset() async => attempts.add('cancel');
}

void main() {
  testWidgets('logged out: opens on the dashboard and asks to log in',
      (tester) async {
    final auth = _FakeAuth();
    late final Directory root;
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      root = await Directory.systemTemp.createTemp('jevvels_start_test');
      // Nothing listens at this address, so no real server is involved
      await Supabase.initialize(
        url: 'http://localhost:1',
        anonKey: 'test',
        authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
          detectSessionInUri: false,
          autoRefreshToken: false,
        ),
      );
      db = await openTestDatabase(root);
      localAccount = LocalAccount(db, await SharedPreferences.getInstance(),
          () => MyBackendConnector(db, Server.prototype), () async {});
    });

    /// Lets the database answer, then draws what it said.
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.pumpWidget(MyApp(
      signIn: SignIn(auth),
      signUp: SignUp(auth),
      signOut: SignOut(auth),
      resetPassword: ResetPassword(auth),
    ));
    expect(find.text('Jevvels'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3)); // the splash screen
    await settle();
    expect(find.byType(Dashboard), findsOneWidget);
    expect(find.text('Log in to see your portfolio'), findsOneWidget);
    expect(find.textContaining('Getting your entries'), findsNothing);
    for (final tile in ['Bills', 'Items', 'Metals']) {
      expect(find.text(tile), findsOneWidget);
    }

    await tester.tapAt(const Offset(20, 20));
    await settle();
    expect(find.text('Login Required'), findsOneWidget);
    await tester.tap(find.text('Login'));
    await settle();
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'nope');
    await tester.ensureVisible(find.text('Enter Jevvels..'));
    await tester.tap(find.text('Enter Jevvels..'));
    await settle();
    expect(auth.attempts, ['a@example.com']);
    expect(find.textContaining('Login failed'), findsOneWidget);
    expect(find.byType(LoginPage), findsOneWidget);

    // Forgotten password: keeps the email that was typed
    Future<void> press(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await settle();
    }

    await press('Forgot password?');
    await press('Send code');
    expect(auth.attempts.last, 'send a@example.com');
    expect(find.textContaining('Send again in'), findsOneWidget);

    Future<void> fill(String key, String text) =>
        tester.enterText(find.byKey(ValueKey(key)), text);
    await fill('code', '123456');
    await fill('password', 'new password');
    await fill('confirm', 'different');
    await press('Set password');
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(auth.attempts.last, 'send a@example.com');

    await fill('confirm', 'new password');
    await press('Set password');
    expect(auth.attempts.last, 'reset a@example.com 123456 new password');
    expect(find.textContaining('wrong or has expired'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5)); // the message goes away
    await settle();
    await press('Back to login');
    expect(auth.attempts.last, 'cancel');
    expect(find.byType(LoginPage), findsOneWidget);

    // A new account whose email must be confirmed first is not logged in
    await press("Don't have an account? Sign Up");
    await tester.enterText(find.byType(TextField).at(0), ' new@example.com ');
    await tester.enterText(find.byType(TextField).at(1), 'new password');
    await tester.enterText(find.byType(TextField).at(2), 'new password');
    await press('Sign Up');
    await settle();
    expect(auth.attempts.last, 'sign up new@example.com');
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.textContaining('sent to new@example.com'), findsOneWidget);
    expect(find.byType(Dashboard), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
    // The database is left open: closing it waits forever for reads that began
    // under the test's fake clock. It ends with this file's process.
    await tester.runAsync(() => root.delete(recursive: true));
  }, skip: skipDatabaseTests != null);
}
