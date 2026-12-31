import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:jevvels/core/database/local_account.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_database.dart';

/// Never reaches a server.
class _FakeConnector extends PowerSyncBackendConnector {
  @override
  Future<PowerSyncCredentials?> fetchCredentials() async => null;
  @override
  Future<void> uploadData(PowerSyncDatabase database) async =>
      throw const SocketException('offline');
}

void main() {
  group('data on this phone', _tests, skip: skipDatabaseTests);
}

void _tests() {
  late Directory root;
  late PowerSyncDatabase db;
  late SharedPreferences prefs;
  late LocalAccount account;

  late int photosDeleted;

  LocalAccount restart() => LocalAccount(
      db, prefs, _FakeConnector.new, () async => photosDeleted++);

  setUp(() async {
    photosDeleted = 0;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    root = await Directory.systemTemp.createTemp('jevvels_account_test');
    db = await openTestDatabase(root);
    account = restart();
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<int> items() async =>
      (await db.get('SELECT count(*) AS n FROM jewelry_items'))['n'] as int;

  Future<void> addRing(String id) => db.writeTransaction((tx) async {
        await tx.execute(
            'INSERT INTO jewelry_items (id, total_weight) VALUES (?, 5.0)',
            [id]);
        await tx.execute(
            'INSERT INTO metals (id, jewelry_item_id, type, weight) '
            "VALUES (?, ?, 'Gold', 5.0)",
            ['$id-metal', id]);
      });

  Future<void> addPhoto(String id) => db.execute(
        'INSERT INTO attachments_queue (id, filename, state) VALUES (?, ?, ?)',
        [id, 'items/$id.jpg', AttachmentState.queuedUpload.index],
      );

  test('a login that ends by itself keeps everything', () async {
    await account.open('aarav');
    await addRing('ring');
    await account.close();

    expect(await items(), 1);
    expect(photosDeleted, 0);
    expect(account.owner, 'aarav');
    expect(account.isOpenFor('aarav'), isFalse, reason: 'no uploads now');

    account = restart();
    expect(await account.open('aarav'), isNull);
    expect(await items(), 1);
    expect((await account.unsaved()).description, '1 entry');
    expect(account.isOpenFor('aarav'), isTrue);
  });

  test('logging out on purpose deletes everything', () async {
    await account.open('aarav');
    await addRing('ring');
    await addPhoto('photo');
    await account.clear();

    expect(await items(), 0);
    expect((await account.unsaved()).isEmpty, isTrue);
    expect(photosDeleted, 1);
    expect(account.owner, isNull);
  });

  test('another user is asked before unsaved data is deleted', () async {
    await account.open('aarav');
    await addRing('ring');
    await account.close();

    final left = await account.open('someone');
    expect(left!.description, '1 entry');
    expect(photosDeleted, 0);
    expect(await items(), 1);
    expect(account.owner, 'aarav');
    expect(account.isOpenFor('someone'), isFalse);

    expect(await account.open('someone', discardOther: true), isNull);
    expect(photosDeleted, 1);
    expect(await items(), 0);
    expect(account.owner, 'someone');
  });

  test('another user never sees data that was already saved', () async {
    await account.open('aarav');
    await addRing('ring');
    await db.execute('DELETE FROM ps_crud'); // as if uploaded
    await account.close();

    expect(await account.open('someone'), isNull);
    expect(await items(), 0);
    expect(account.owner, 'someone');
  });

  test('counts entries, photos, refused and other changes', () async {
    expect((await account.unsaved()).isEmpty, isTrue);

    await db.execute("INSERT INTO shops (id, name) VALUES ('s', 'Shop')");
    expect((await account.unsaved()).description, 'some changes');

    await addRing('a');
    await addRing('b');
    await addPhoto('p');
    expect((await account.unsaved()).description, '2 entries and 1 photo');

    await db.execute('DELETE FROM ps_crud');
    await db.execute('DELETE FROM attachments_queue');
    await db.execute(
        'INSERT INTO rejected_changes (id, table_name, row_id, op, data) '
        "VALUES ('r', 'metals', 'm', 'PUT', '{\"jewelry_item_id\":\"a\"}')");
    final refused = await account.unsaved();
    expect(refused.description, '1 entry');
    expect(refused.canUpload, isFalse, reason: 'waiting would not help');
  });

  test('logging out waits for uploads, but not forever', () async {
    await addRing('ring');
    await addPhoto('photo');
    var nudged = 0;

    final stuck = await account.finishUploads(
      retryPhotos: () => nudged++,
      timeout: const Duration(milliseconds: 500),
    );
    expect(stuck.description, '1 entry and 1 photo');
    expect(nudged, 1);

    Future<void>.delayed(const Duration(milliseconds: 400), () async {
      await db.execute('DELETE FROM ps_crud');
      await db.execute('DELETE FROM attachments_queue');
    });
    final done = await account.finishUploads(retryPhotos: () {});
    expect(done.isEmpty, isTrue);
  });

  test('logging out waits for photos of deleted entries, without a warning',
      () async {
    await queuePhoto(db, AttachmentState.queuedDelete,
        (id: 'p', path: 'items/p.jpg'));
    expect((await account.unsaved()).isEmpty, isTrue);

    var retried = false;
    final left = await account.finishUploads(retryPhotos: () {
      retried = true;
      Timer(const Duration(milliseconds: 400),
          () => db.execute('DELETE FROM attachments_queue'));
    });
    expect([retried, left.isEmpty], [true, true]);
    expect(await db.getAll('SELECT * FROM attachments_queue'), isEmpty);
  });
}
