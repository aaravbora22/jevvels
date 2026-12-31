import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/core/database/powersync_connector.dart';
import 'package:jevvels/core/config/server.dart';
import 'package:jevvels/core/database/rejected_changes.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/test_database.dart';

/// Refuses metals without a type, as the real server does.
class _FakeServer extends MyBackendConnector {
  final saved = <String>[];
  bool offline = false;
  _FakeServer(PowerSyncDatabase db) : super(db, Server.prototype);

  @override
  Future<void> sendChange(CrudEntry op) async {
    if (offline) throw const SocketException('offline');
    if (op.op == UpdateType.delete) {
      throw const PostgrestException(message: 'in use', code: '23503');
    }
    if (op.table == 'metals' && op.opData!['type'] == null) {
      throw const PostgrestException(message: 'null type', code: '23502');
    }
    saved.add(op.id);
  }
}

void main() {
  group('server refusals', _tests, skip: skipDatabaseTests);
}

void _tests() {
  late Directory root;
  late PowerSyncDatabase db;
  late _FakeServer server;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('jevvels_rejected_test');
    db = await openTestDatabase(root);
    server = _FakeServer(db);
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<int> waiting() async =>
      (await db.get('SELECT count(*) AS n FROM ps_crud'))['n'] as int;
  Future<List<RejectedChange>> rejected() => RejectedChange.watchAll(db).first;

  Future<void> addBadAndGoodMetal() => db.writeTransaction((tx) async {
        await tx.execute(
            "INSERT INTO metals (id, weight, karat) VALUES ('bad', 5.5, 22)");
        await tx.execute("INSERT INTO metals (id, type, weight) "
            "VALUES ('good', 'Gold', 3.0)");
      });

  test('keeps a refused change and still sends the rest', () async {
    await addBadAndGoodMetal();
    await server.uploadData(db);

    expect(server.saved, ['good']);
    expect(await waiting(), 0);
    final change = (await rejected()).single;
    expect(change.rowId, 'bad');
    expect(change.data, {'weight': 5.5, 'karat': 22});
    expect(change.reason, 'A required detail is missing.');
  });

  test('trying again queues the same data for upload', () async {
    await addBadAndGoodMetal();
    await server.uploadData(db);
    await db.execute("DELETE FROM ps_data__metals WHERE id = 'bad'");

    await RejectedChange.retry(db, await rejected());
    expect(await rejected(), isEmpty);
    final row = await db.get("SELECT * FROM metals WHERE id = 'bad'");
    expect(row['weight'], 5.5);
    expect(row['karat'], 22);
    expect(await waiting(), 1);

    await server.uploadData(db); // refused again: kept again
    expect(await rejected(), hasLength(1));
  });

  test('being offline is not a refusal', () async {
    await addBadAndGoodMetal();
    server.offline = true;
    await expectLater(server.uploadData(db), throwsA(isA<SocketException>()));
    expect(await waiting(), 2);
    expect(await rejected(), isEmpty);
  });

  test('a refused delete is not reported', () async {
    await db.execute("INSERT INTO shops (id, name) VALUES ('s', 'Shop')");
    await server.uploadData(db);
    await db.execute("DELETE FROM shops WHERE id = 's'");
    await server.uploadData(db);
    expect(await waiting(), 0);
    expect(await rejected(), isEmpty);
  });

  test('removing clears the list', () async {
    await addBadAndGoodMetal();
    await server.uploadData(db);
    await RejectedChange.remove(db, await rejected());
    expect(await rejected(), isEmpty);
  });
}
