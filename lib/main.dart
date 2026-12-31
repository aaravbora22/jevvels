import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:jevvels/features/app_lock/app_lock.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:jevvels/features/auth/presentation/pages/splash_screen.dart';
import 'package:jevvels/core/config/server.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jevvels/features/entries/data/photo_uploads.dart';
import 'package:jevvels/core/ui/ui.dart';

import 'package:jevvels/features/auth/data/datasources/supabase_auth_datasource.dart';
import 'package:jevvels/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:jevvels/features/auth/domain/usecases/reset_password.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_in.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_up.dart';
import 'package:jevvels/features/auth/domain/usecases/sign_out.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';

import 'package:jevvels/features/auth/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/features/auth/presentation/pages/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jevvels/core/database/local_account.dart';
import 'package:jevvels/core/database/powersync_connector.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Pick the live or the prototype server, and load its key
  final server = Server.forFlavor(appFlavor);
  await dotenv.load(fileName: server.keyFile);

  // 2. Init Supabase
  await Supabase.initialize(
    url: server.supabaseUrl,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  // 3. Open PowerSync DB
  await openPowerSyncDatabase();
  startPhotoUploads(db);

  // 4. Auth / connector wiring
  final auth = Supabase.instance.client.auth;

  localAccount = LocalAccount(
    db,
    await SharedPreferences.getInstance(),
    () => MyBackendConnector(db, server),
    photoUploads.deleteLocalPhotos,
  );

  final user = auth.currentUser;
  if (user != null && await localAccount.open(user.id) != null) {
    // The app closed before this user was asked about the previous user's
    // unsaved entries. Logging in again asks.
    await signOutOfSupabase();
  }

  auth.onAuthStateChange.listen((data) async {
    final user = data.session?.user;
    if (data.event == AuthChangeEvent.signedIn && user != null) {
      await localAccount.open(user.id);
    } else if (data.event == AuthChangeEvent.signedOut) {
      await localAccount.close();
    }
  }, onError: (Object e) => debugPrint('Login problem: $e'));

  // 5. Auth DI
  final datasource = SupabaseAuthDatasource();
  final repository = AuthRepositoryImpl(datasource);
  final signIn = SignIn(repository);
  final signUp = SignUp(repository);
  final signOut = SignOut(repository);
  final resetPassword = ResetPassword(repository);

  await JevThemeMode.instance.load();
  await MetalPriceStore.instance.load();
  MetalPriceStore.instance.keepLive();
  await AppLock.instance.load();

  runApp(
    MyApp(
      signIn: signIn,
      signUp: signUp,
      signOut: signOut,
      resetPassword: resetPassword,
      isPrototype: server.isPrototype,
    ),
  );
}

class MyApp extends StatelessWidget {
  static final _navigator = GlobalKey<NavigatorState>();

  final SignIn signIn;
  final SignUp signUp;
  final SignOut signOut;
  final ResetPassword resetPassword;

  /// Marks every screen, so test data is never mistaken for the real thing.
  final bool isPrototype;

  const MyApp({
    super.key,
    required this.signIn,
    required this.signUp,
    required this.signOut,
    required this.resetPassword,
    this.isPrototype = false,
  });

  static void _openLogin({bool expired = false}) =>
      _navigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => LoginPage(expired: expired)),
        (route) => false,
      );

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(
          lazy: false, // must notice a login that ends during the splash
          create: (_) => AuthBloc(
            signIn: signIn,
            signUp: signUp,
            signOut: signOut,
            resetPassword: resetPassword,
          ),
        ),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: JevThemeMode.instance,
        builder: (context, mode, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Jevvels',
          navigatorKey: _navigator,
          theme: jevTheme(Brightness.light),
          darkTheme: jevTheme(Brightness.dark),
          themeMode: mode,
          // For pages without an app bar, which would set this itself
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: jevStatusBar(Theme.of(context).brightness),
            // Whatever page is open, being logged out leads to the login page
            child: BlocListener<AuthBloc, bloc_auth.AuthState>(
              listenWhen: (_, state) => state is bloc_auth.AuthUnauthenticated,
              listener: (_, state) {
                AppLock.instance.release(); // nothing left to protect
                _openLogin(
                    expired: (state as bloc_auth.AuthUnauthenticated).expired);
              },
              child: AppLockGate(
                lock: AppLock.instance,
                isLoggedIn: () =>
                    Supabase.instance.client.auth.currentSession != null,
                onUsePassword: _openLogin,
                child: isPrototype
                    ? Banner(
                        message: 'V2 TEST',
                        location: BannerLocation.topEnd,
                        child: child!,
                      )
                    : child!,
              ),
            ),
          ),
          home: const JevvelsSplashScreen(),
        ),
      ),
    );
  }
}
