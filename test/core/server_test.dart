import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/core/config/server.dart';

/// Runs the check that is part of every iOS build.
Future<ProcessResult> _check(
  String configuration,
  String bundleId, {
  String? flavor,
  String defines = '',
}) =>
    Process.run('/bin/sh', ['ios/Flutter/check_version.sh'], environment: {
      'CONFIGURATION': configuration,
      'PRODUCT_BUNDLE_IDENTIFIER': bundleId,
      'DART_DEFINES': defines,
      if (flavor != null) 'FLAVOR': flavor,
    });

void main() {
  const v2Define = 'RkxVVFRFUl9BUFBfRkxBVk9SPXYy'; // FLUTTER_APP_FLAVOR=v2
  const app = 'com.vasskep.jevvel';

  test('each version only knows its own server', () {
    expect(Server.forFlavor(null), same(Server.live));
    expect(Server.forFlavor('v2'), same(Server.prototype));
    expect(() => Server.forFlavor('other'), throwsArgumentError);

    expect(Server.live.supabaseUrl, contains('pdktygrzzkskuhbqevdi'));
    expect(Server.live.powerSyncUrl, contains('687b42e9084dcafd4bbe2461'));
    expect(Server.prototype.supabaseUrl, contains('ebstzwfjueqmyedbsxcf'));
    expect(Server.prototype.powerSyncUrl, contains('6b337657fe1a03f6cc887444'));
  });

  test('matching builds are allowed', () async {
    expect((await _check('Release', app)).exitCode, 0);
    expect(
        (await _check('Debug-v2', '$app.v2', flavor: 'v2', defines: v2Define))
            .exitCode,
        0);
  });

  test('an App Store build with v2 left over is refused', () async {
    expect((await _check('Release', app, defines: v2Define)).exitCode, 1);
    expect((await _check('Release', app, flavor: 'v2')).exitCode, 1);
  });

  test('a v2 build prepared for live, or with the live app ID, is refused',
      () async {
    expect((await _check('Release-v2', '$app.v2')).exitCode, 1);
    expect(
        (await _check('Release-v2', app, flavor: 'v2', defines: v2Define))
            .exitCode,
        1);
  });
}
