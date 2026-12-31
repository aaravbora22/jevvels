import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/auth/data/datasources/supabase_auth_datasource.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stands in for Supabase's login server, on this Mac. The code is 123456 and
/// works once.
class _LoginServer {
  final HttpServer _server;
  final calls = <String>[];
  var _used = false;

  _LoginServer(this._server) {
    _server.listen((request) async {
      final path = request.uri.path.split('/').last;
      final text = await utf8.decodeStream(request);
      final body = text.isEmpty ? {} : jsonDecode(text) as Map;
      calls.add(path);
      final (status, reply) = switch (path) {
        'signup' => (
            200,
            {..._user, 'identities': body['email'] == 'new@example.com' ? [_identity] : []}
          ),
        'recover' => (200, <String, dynamic>{}),
        'verify' => _verify(body),
        'user' when (body['password'] as String).length < 8 => (
            422,
            {'code': 'weak_password', 'msg': 'Too weak'}
          ),
        'user' => (200, _user),
        _ => (204, <String, dynamic>{}),
      };
      request.response.statusCode = status;
      request.response.headers
        ..contentType = ContentType.json
        ..set('x-supabase-api-version', '2024-01-01');
      if (status != 204) request.response.write(jsonEncode(reply));
      await request.response.close();
    });
  }

  String get url => 'http://localhost:${_server.port}';
  Future<void> close() => _server.close(force: true);

  static const _identity = {
    'id': 'aarav',
    'user_id': 'aarav',
    'identity_id': 'i',
    'provider': 'email',
    'identity_data': <String, dynamic>{},
    'created_at': '2026-01-01T00:00:00Z',
    'last_sign_in_at': '2026-01-01T00:00:00Z',
  };

  static const _user = {
    'id': 'aarav',
    'aud': 'authenticated',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
  };

  (int, Map<String, dynamic>) _verify(Map body) {
    if (_used || body['token'] != '123456' || body['type'] != 'recovery') {
      return (403, {'code': 'otp_expired', 'msg': 'Expired'});
    }
    _used = true;
    String part(Object o) =>
        base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    return (
      200,
      {
        'access_token': '${part({'alg': 'none'})}.${part({'exp': exp})}.x',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'r',
        'user': _user,
      }
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _LoginServer server;
  late SupabaseAuthDatasource auth;

  setUp(() async {
    HttpOverrides.global = null; // the test framework blocks even localhost
    SharedPreferences.setMockInitialValues({});
    server = _LoginServer(await HttpServer.bind('localhost', 0));
    await Supabase.initialize(
      url: server.url,
      anonKey: 'test',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
    auth = SupabaseAuthDatasource();
  });

  tearDown(() async {
    await Supabase.instance.dispose();
    await server.close();
  });

  Session? session() => Supabase.instance.client.auth.currentSession;
  Matcher refused(String code) =>
      throwsA(isA<AuthException>().having((e) => e.code, 'code', code));

  test('a new account that needs its email confirmed is not logged in',
      () async {
    await auth.signUp('new@example.com', 'long enough');
    expect(session(), isNull);
  });

  test('signing up with a taken email says so', () async {
    await expectLater(auth.signUp('taken@example.com', 'long enough'),
        refused('user_already_exists'));
  });

  test('the right code sets the password and logs in', () async {
    await auth.sendResetCode('a@example.com');
    await auth.resetPassword('a@example.com', '123456', 'long enough');
    expect(server.calls, ['recover', 'verify', 'user']);
    expect(session(), isNotNull);

    await auth.cancelReset(); // finished, so this must not log out
    expect(session(), isNotNull);
  });

  test('a wrong code changes nothing', () async {
    await expectLater(auth.resetPassword('a@example.com', '1', 'long enough'),
        refused('otp_expired'));
    expect(server.calls, ['verify']);
    expect(session(), isNull);
  });

  test('a refused password can be corrected with the same code', () async {
    await expectLater(auth.resetPassword('a@example.com', '123456', 'short'),
        refused('weak_password'));
    await auth.resetPassword('a@example.com', '123456', 'long enough');
    expect(server.calls, ['verify', 'user', 'user']);
  });

  test('giving up after the code was accepted logs out', () async {
    await expectLater(auth.resetPassword('a@example.com', '123456', 'short'),
        refused('weak_password'));
    expect(session(), isNotNull);
    await auth.cancelReset();
    expect(session(), isNull);
  });
}
