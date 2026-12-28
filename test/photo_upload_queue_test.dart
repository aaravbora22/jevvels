import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/new_entry/supabase_powersync_images.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';

import 'support/test_database.dart';

class _FakeBucket extends AbstractRemoteStorageAdapter {
  bool online = false;
  int attempts = 0;
  final files = <String, Uint8List>{};

  @override
  Future<void> uploadFile(String filename, File file,
      {String mediaType = 'image/jpeg'}) async {
    attempts++;
    if (!online) throw const SocketException('offline');
    files[filename] = await file.readAsBytes();
  }

  @override
  Future<Uint8List> downloadFile(String filename) async => files[filename]!;

  @override
  Future<void> deleteFile(String filename) async => files.remove(filename);
}

class _TestQueue extends AttachmentSyncQueue {
  final Directory root;
  _TestQueue(super.db, super.remoteStorage, this.root);

  @override
  Future<String> getStorageDirectory() async => '${root.path}/attachments';
}

Future<void> _waitFor(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue, reason: 'timed out');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const connectivity =
      EventChannel('dev.fluttercommunity.plus/connectivity_status');
  MockStreamHandlerEventSink? network;

  late Directory root;
  late File photo;
  late _FakeBucket bucket;

  Future<PowerSyncDatabase> openApp() => openTestDatabase(root);

  Future<int> queued(PowerSyncDatabase db) async =>
      (await db.get('SELECT count(*) AS n FROM attachments_queue'))['n'] as int;

  // Once for the whole file: the plugin keeps a single stream open.
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      connectivity,
      MockStreamHandler.inline(onListen: (_, sink) => network = sink),
    );
  });

  setUp(() async {
    root = await Directory.systemTemp.createTemp('jevvels_photo_test');
    photo = File('${root.path}/picked.jpg');
    await photo.writeAsBytes(List.generate(5000, (i) => i % 256));
    bucket = _FakeBucket();
  });

  tearDown(() => root.delete(recursive: true));

  test('a photo saved offline uploads after an app restart', () async {
    var db = await openApp();
    final firstRun = _TestQueue(db, bucket, root);
    await firstRun.start();
    final path =
        await firstRun.savePhoto(photo, 'abc', AttachmentSyncQueue.itemsFolder);
    expect(path, 'items/abc.jpg');
    await _waitFor(() => bucket.attempts > 0);
    expect(await queued(db), 1);
    await db.close();
    await photo.delete(); // iOS clears picked photos from its temp folder

    bucket.online = true;
    db = await openApp();
    // Before the fix nothing started the queue here, so the photo stayed put.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(bucket.files, isEmpty);

    await _TestQueue(db, bucket, root).start();
    await _waitFor(() => bucket.files.containsKey('items/abc.jpg'));
    expect(bucket.files['items/abc.jpg'], hasLength(5000));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await queued(db), 0);
    await db.close();
  }, skip: skipDatabaseTests);

  test('photos saved offline upload when the network returns', () async {
    final db = await openApp();
    final queue = _TestQueue(db, bucket, root);
    await queue.start();
    await queue.savePhoto(photo, 'one', AttachmentSyncQueue.billsFolder);
    await queue.savePhoto(photo, 'two', AttachmentSyncQueue.itemsFolder);
    await _waitFor(() => bucket.attempts > 0);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(await queued(db), 2);

    bucket.online = true;
    network!.success(['wifi']);
    await _waitFor(() => bucket.files.length == 2);
    expect(bucket.files.keys, containsAll(['bills/one.jpg', 'items/two.jpg']));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await queued(db), 0);
    await db.close();
  }, skip: skipDatabaseTests);
}
