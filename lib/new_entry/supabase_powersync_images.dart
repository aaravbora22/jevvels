// lib/new_entry/supabase_powersync_images.dart
import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';

import 'package:jevvels/new_entry/supabase_storage_adapter.dart';
import 'package:jevvels/powersync/entries.dart';
import 'package:uuid/uuid.dart';

/// The app's only photo upload queue. Started once in main(), so photos left
/// over from an earlier session upload without opening the Add Entry page.
late final AttachmentSyncQueue photoUploads;

void startPhotoUploads(PowerSyncDatabase db) {
  photoUploads = AttachmentSyncQueue(db, SupabaseStorageAdapter('images'));
  unawaited(photoUploads.start().catchError((Object e) {
    debugPrint('Could not start photo uploads: $e');
  }));
}

class AttachmentSyncQueue extends AbstractAttachmentQueue {
  static const billsFolder = 'bills';
  static const itemsFolder = 'items';

  AttachmentSyncQueue(
    PowerSyncDatabase db,
    AbstractRemoteStorageAdapter remoteStorage,
  ) : super(
          db: db,
          remoteStorage: remoteStorage,
          subdirectories: const [billsFolder, itemsFolder],
        );

  /// Starts uploading, and retries whenever the network returns or the app is
  /// reopened. [init] also retries every few minutes and on PowerSync connect.
  Future<void> start() async {
    await init();

    Connectivity().onConnectivityChanged.listen((results) {
      if (!results.contains(ConnectivityResult.none)) retryNow();
    });
    AppLifecycleListener(onResume: retryNow);
  }

  /// Tries waiting photos again without waiting for the next timer.
  void retryNow() {
    unawaited(syncingService.runSync().catchError((Object e) {
      debugPrint('Photo upload retry failed: $e');
    }));
  }

  /// Copies [picked] into the app's own storage. It only uploads once it is
  /// queued, which saving its entry does.
  Future<EntryPhoto> keepPhoto(File picked, String folder) async {
    final id = const Uuid().v4();
    final path = '$folder/$id.jpg';
    final target = File(await getLocalUri(path));

    await target.parent.create(recursive: true);
    await picked.copy(target.path);
    return (id: id, path: path);
  }

  /// Removes a photo from this phone whose entry could not be saved.
  Future<void> dropPhoto(EntryPhoto photo) async =>
      localStorage.deleteFile(await getLocalUri(photo.path));

  final _downloads = <String, Future<File>>{};
  int _cleared = 0;

  /// The photo stored at [remotePath] in the bucket. Downloads it the first
  /// time and keeps it, so it also shows offline. Null when there is no photo;
  /// throws when it isn't on this phone and can't be downloaded.
  Future<File?> photoFile(String? remotePath) async {
    if (remotePath == null || remotePath.isEmpty) return null;
    if (remotePath.startsWith('/') || remotePath.split('/').contains('..')) {
      throw ArgumentError('Not a photo path: $remotePath');
    }
    final file = File(await getLocalUri(remotePath));
    if (await file.exists()) return file;
    return _downloads[remotePath] ??= _download(remotePath, file)
        .whenComplete(() {
      // Not `=>`: that would return this same future and wait for itself
      _downloads.remove(remotePath);
    });
  }

  Future<File> _download(String remotePath, File target) async {
    final cleared = _cleared;
    final bytes = await remoteStorage
        .downloadFile(remotePath)
        .timeout(const Duration(minutes: 1));
    if (cleared != _cleared) throw StateError('Logged out meanwhile');

    // Renamed when complete, so a half-written photo is never shown
    await target.parent.create(recursive: true);
    final part = await File('${target.path}.part').writeAsBytes(bytes);
    return part.rename(target.path);
  }

  /// Deletes every photo from this phone, not from the bucket.
  Future<void> deleteLocalPhotos() async {
    _cleared++;
    for (final folder in const [billsFolder, itemsFolder]) {
      final dir = Directory('${await getStorageDirectory()}/$folder');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
    }
  }

  @override
  Future<Attachment> saveFile(String fileId, int size) =>
      throw UnsupportedError('saveEntry queues photos');

  @override
  Future<Attachment> deleteFile(String fileId) =>
      throw UnsupportedError('deleteEntry queues photos');

  /// Photos are never queued for download, so there is nothing
  /// to watch.
  @override
  StreamSubscription<void> watchIds({String fileExtension = 'jpg'}) {
    return const Stream<void>.empty().listen(null);
  }
}
