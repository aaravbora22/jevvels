// lib/new_entry/supabase_powersync_images.dart
import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';

import 'package:jevvels/new_entry/supabase_storage_adapter.dart';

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

  /// Copies [picked] into the app's own storage and queues it for upload.
  /// Returns the path the photo will have in the Supabase bucket.
  Future<String> savePhoto(File picked, String id, String folder) async {
    final remotePath = '$folder/$id.jpg';
    final target = File(await getLocalUri(remotePath));

    await target.parent.create(recursive: true);
    await picked.copy(target.path);
    await saveFile(id, await target.length(), folder: folder);

    return remotePath;
  }

  @override
  Future<Attachment> saveFile(
    String fileId,
    int size, {
    String mediaType = 'image/jpeg',
    String folder = itemsFolder,
  }) {
    final path = '$folder/$fileId.jpg';

    return attachmentsService.saveAttachment(Attachment(
      id: fileId,
      filename: path, // key in the Supabase bucket
      localUri: path, // relative path under attachments/
      state: AttachmentState.queuedUpload.index,
      mediaType: mediaType,
      size: size,
    ));
  }

  @override
  Future<Attachment> deleteFile(String fileId, {String folder = itemsFolder}) {
    final path = '$folder/$fileId.jpg';

    return attachmentsService.saveAttachment(Attachment(
      id: fileId,
      filename: path,
      localUri: path,
      state: AttachmentState.queuedDelete.index,
    ));
  }

  /// Upload-only: photos are never queued for download, so there is nothing
  /// to watch.
  @override
  StreamSubscription<void> watchIds({String fileExtension = 'jpg'}) {
    return const Stream<void>.empty().listen(null);
  }
}
