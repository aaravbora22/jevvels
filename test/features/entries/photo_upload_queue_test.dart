import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jevvels/features/entries/data/photo_uploads.dart';
import 'package:jevvels/features/entries/data/entries.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';

import '../../support/test_database.dart';

class _FakeBucket extends AbstractRemoteStorageAdapter {
  bool online = false;
  int attempts = 0;
  int downloads = 0;
  final files = <String, Uint8List>{};

  @override
  Future<void> uploadFile(String filename, File file,
      {String mediaType = 'image/jpeg'}) async {
    attempts++;
    if (!online) throw const SocketException('offline');
    files[filename] = await file.readAsBytes();
  }

  @override
  Future<Uint8List> downloadFile(String filename) async {
    downloads++;
    if (!online) throw const SocketException('offline');
    return files[filename]!;
  }

  @override
  Future<void> deleteFile(String filename) async {
    if (!online) throw const SocketException('offline');
    files.remove(filename);
  }
}

class _TestQueue extends AttachmentSyncQueue {
  final Directory root;
  _TestQueue(super.db, super.remoteStorage, this.root);

  /// Keeps [picked] and queues it, as saving an entry does.
  Future<EntryPhoto> add(File picked, String folder) async {
    final photo = await keepPhoto(picked, folder);
    await queuePhoto(db, AttachmentState.queuedUpload, photo);
    return photo;
  }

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
    final (id: _, :path) =
        await firstRun.add(photo, AttachmentSyncQueue.itemsFolder);
    expect(path, startsWith('items/'));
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
    await _waitFor(() => bucket.files.containsKey(path));
    expect(bucket.files[path], hasLength(5000));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await queued(db), 0);
    await db.close();
  }, skip: skipDatabaseTests);

  test('photos saved offline upload when the network returns', () async {
    final db = await openApp();
    final queue = _TestQueue(db, bucket, root);
    await queue.start();
    final one = await queue.add(photo, AttachmentSyncQueue.billsFolder);
    final two = await queue.add(photo, AttachmentSyncQueue.itemsFolder);
    await _waitFor(() => bucket.attempts > 0);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(await queued(db), 2);

    bucket.online = true;
    network!.success(['wifi']);
    await _waitFor(() => bucket.files.length == 2);
    expect(bucket.files.keys, containsAll([one.path, two.path]));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(await queued(db), 0);
    await db.close();
  }, skip: skipDatabaseTests);

  test('photos show offline once they have been on this phone', () async {
    final db = await openApp();
    final queue = _TestQueue(db, bucket, root);

    // One just added here, never downloaded
    final mine = (await queue.add(photo, 'items')).path;
    expect(await (await queue.photoFile(mine))!.length(), 5000);
    expect(bucket.downloads, 0);

    // One added on another phone
    bucket.files['bills/other.jpg'] = Uint8List(300);
    await expectLater(queue.photoFile('bills/other.jpg'),
        throwsA(isA<SocketException>()));
    bucket.online = true;
    final both = await Future.wait(
        [queue.photoFile('bills/other.jpg'), queue.photoFile('bills/other.jpg')]);
    expect(await both.first!.length(), 300);
    expect(bucket.downloads, 2, reason: 'one failed, one shared');
    bucket.online = false;
    expect(await queue.photoFile('bills/other.jpg'), isNotNull);

    expect(await queue.photoFile(null), isNull);
    await expectLater(queue.photoFile('items/../../x'), throwsArgumentError);

    await queue.deleteLocalPhotos();
    await expectLater(queue.photoFile(mine), throwsA(isA<SocketException>()));
    await queue.keepPhoto(photo, 'items'); // still works after
    await db.close();
  }, skip: skipDatabaseTests);

  test('a photo of an entry that was never saved does not upload', () async {
    final db = await openApp();
    final queue = _TestQueue(db, bucket, root);
    bucket.online = true;
    await queue.start();

    final kept = await queue.keepPhoto(photo, 'items');
    await queue.syncingService.runSync();
    expect(bucket.attempts, 0);

    await queue.dropPhoto(kept);
    expect(await File(await queue.getLocalUri(kept.path)).exists(), isFalse);
    await queue.dropPhoto(kept); // already gone: fine
    await db.close();
  }, skip: skipDatabaseTests);

  test('deleting an entry offline removes its photos online later', () async {
    final db = await openApp();
    final queue = _TestQueue(db, bucket, root);
    bucket.online = true;
    await queue.start();
    Future<(String, EntryPhoto)> save() async {
      final itemPhoto = await queue.keepPhoto(photo, 'items');
      final id = await saveEntry(db,
          userId: 'aarav',
          category: 'Ring',
          shop: '',
          totalWeight: 1,
          notes: '',
          metals: [(type: 'Gold', weight: 1, karat: 22, purity: null)],
          price: (total: null, makingCost: null, metalRate: null),
          itemPhoto: itemPhoto);
      return (id, itemPhoto);
    }

    final (uploaded, first) = await save();
    await _waitFor(() => bucket.files.containsKey(first.path));
    await Future<void>.delayed(const Duration(milliseconds: 200));

    bucket.online = false;
    await deleteEntry(db, uploaded);
    // One that never got to upload must not appear later either
    final (waiting, second) = await save();
    await deleteEntry(db, waiting);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(bucket.files.keys, [first.path]);
    expect(await queued(db), 2, reason: 'both deletions wait');

    bucket.online = true;
    network!.success(['wifi']);
    await _waitFor(() => bucket.files.isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(await queued(db), 0);
    for (final p in [first, second]) {
      expect(await File(await queue.getLocalUri(p.path)).exists(), isFalse);
    }
    await db.close();
  }, skip: skipDatabaseTests);
}
