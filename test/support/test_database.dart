// The real PowerSync database, running on a Mac. Needs `pod install` to have
// been run in ios/ and Homebrew's sqlite.
import 'dart:ffi';
import 'dart:io';

import 'package:jevvels/core/database/schema.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync/sqlite3_common.dart';
import 'package:powersync/sqlite_async.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/open.dart' as sqlite_open;

const _sqliteLib = '/opt/homebrew/opt/sqlite/lib/libsqlite3.dylib';
const _powersyncLib =
    'ios/Pods/powersync-sqlite-core/powersync-sqlite-core.xcframework/'
    'macos-arm64_x86_64/powersync-sqlite-core.framework/powersync-sqlite-core';

class _TestOpenFactory extends PowerSyncOpenFactory {
  final String libraryPath;
  _TestOpenFactory({required super.path, required this.libraryPath});

  @override
  CommonDatabase open(SqliteOpenOptions options) {
    sqlite_open.open.overrideFor(sqlite_open.OperatingSystem.macOS,
        () => DynamicLibrary.open(_sqliteLib));
    return super.open(options);
  }

  @override
  String getLibraryForPlatform({String? path = '.'}) => libraryPath;
}

/// A reason to skip database tests, or null when they can run.
final String? skipDatabaseTests = () {
  final missing =
      [_sqliteLib, _powersyncLib].where((path) => !File(path).existsSync());
  return missing.isEmpty ? null : 'Missing: ${missing.join(', ')}';
}();

Future<PowerSyncDatabase> openTestDatabase(Directory root) async {
  final db = PowerSyncDatabase.withFactory(
    _TestOpenFactory(
      path: '${root.path}/test.db',
      libraryPath: File(_powersyncLib).absolute.path,
    ),
    schema: schema,
  );
  await db.initialize();
  return db;
}
