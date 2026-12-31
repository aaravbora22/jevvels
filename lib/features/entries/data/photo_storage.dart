import 'dart:io';
import 'dart:typed_data';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:jevvels/core/database/local_account.dart';

class SupabaseStorageAdapter extends AbstractRemoteStorageAdapter {
  final String bucket;
  SupabaseStorageAdapter(this.bucket);

  /// Uploads run one at a time, so a stalled one must not block the rest.
  static const _uploadTimeout = Duration(minutes: 2);

  void _checkSignedIn() {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (!localAccount.isOpenFor(userId)) {
      // Signed out, or another user's photo: it waits for its own user.
      // Deleting would even seem to work, as the server just skips the file.
      throw StateError('Not signed in; photo change postponed');
    }
  }

  @override
  Future<void> uploadFile(
    String filename,
    File file, {
    String mediaType = 'image/jpeg',
  }) async {
    _checkSignedIn();

    // supabase storage upload API returns void on success
    await Supabase.instance.client
        .storage
        .from(bucket)
        .upload(
          filename,
          file,
          fileOptions: const FileOptions(upsert: true),
        )
        .timeout(_uploadTimeout);
  }

  @override
  Future<void> deleteFile(String filename) async {
    _checkSignedIn();

    // supabase storage remove API takes a list of paths
    await Supabase.instance.client
        .storage
        .from(bucket)
        .remove([filename]);
  }

  @override
  Future<Uint8List> downloadFile(String filename) async {
    // supabase STorage download API returns the raw bytes
    final data = await Supabase.instance.client
        .storage
        .from(bucket)
        .download(filename);
    return data;
  }
}
