import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:jevvels/src/pages/splash_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:jevvels/ui/ui.dart';

import 'package:jevvels/authentication/data/datasources/supabase_auth_datasource.dart';
import 'package:jevvels/authentication/data/repositories/auth_respository_impl.dart';
import 'package:jevvels/authentication/domain/usecases/sign_in.dart';
import 'package:jevvels/authentication/domain/usecases/sign_up.dart';
import 'package:jevvels/authentication/domain/usecases/sign_out.dart';
import 'package:jevvels/authentication/presentation/bloc/auth_bloc.dart';

import 'package:jevvels/authentication/presentation/bloc/auth_state.dart'
    as bloc_auth;
import 'package:jevvels/authentication/presentation/pages/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'powersync/local_account.dart';
import 'powersync/powersync_connector.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Load env
  await dotenv.load(fileName: '.env');

  // 2. Init Supabase
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  // 3. Open PowerSync DB
  await openPowerSyncDatabase();
  startPhotoUploads(db);

  // // 🔥 One-time: wipe old attachment queue rows
  // await db.execute('DELETE FROM attachments_queue');
  // print('✅ attachments_queue cleared');

  // 4. Auth / connector wiring
  final auth = Supabase.instance.client.auth;

  localAccount = LocalAccount(
    db,
    await SharedPreferences.getInstance(),
    () => MyBackendConnector(db),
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

  await JevThemeMode.instance.load();

  runApp(
    MyApp(
      signIn: signIn,
      signUp: signUp,
      signOut: signOut,
    ),
  );
}


/// 🔧 One-time cleanup of stale attachment rows that used old filenames
Future<void> cleanupOldAttachments() async {
  // Optional: inspect what's there before deleting
  final rows = await db.execute(
    'SELECT id, filename, state FROM attachments_queue',
  );
  for (final row in rows) {
    print(
      '🧹 attachments_queue row -> '
      'id=${row['id']}, filename=${row['filename']}, state=${row['state']}',
    );
  }

  // ✅ Delete only "old-style" filenames (no bills/ or items/ prefix)
  await db.execute(
    "DELETE FROM attachments_queue "
    "WHERE filename NOT LIKE 'bills/%' AND filename NOT LIKE 'items/%'",
  );

  print('✅ Cleanup complete: removed old attachment queue entries');
}

class MyApp extends StatelessWidget {
  static final _navigator = GlobalKey<NavigatorState>();

  final SignIn signIn;
  final SignUp signUp;
  final SignOut signOut;

  const MyApp({
    super.key,
    required this.signIn,
    required this.signUp,
    required this.signOut,
  });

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
              listener: (_, state) =>
                  _navigator.currentState?.pushAndRemoveUntil(
                MaterialPageRoute(
                  builder: (_) => LoginPage(
                    expired:
                        (state as bloc_auth.AuthUnauthenticated).expired,
                  ),
                ),
                (route) => false,
              ),
              child: child!,
            ),
          ),
          home: const JevvelsSplashScreen(),
        ),
      ),
    );
  }
}
