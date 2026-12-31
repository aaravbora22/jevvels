import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:powersync/powersync.dart';
import 'package:powersync_attachments_helper/powersync_attachments_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

late final LocalAccount localAccount;

/// What is on this phone but not on the server.
class UnsavedData {
  final int entries;
  final int photos;

  /// Changes that can still upload by themselves, unlike refused ones.
  final bool canUpload;

  final bool _anyChange;

  const UnsavedData._(
      this.entries, this.photos, this.canUpload, this._anyChange);

  bool get isEmpty => !_anyChange && photos == 0;

  /// For example "2 entries and 1 photo".
  String get description {
    final parts = [
      if (entries > 0) '$entries ${entries == 1 ? 'entry' : 'entries'}',
      if (entries == 0 && _anyChange) 'some changes',
      if (photos > 0) '$photos ${photos == 1 ? 'photo' : 'photos'}',
    ];
    return parts.join(' and ');
  }
}

/// Knows whose data is on this phone, and is the only thing that deletes it.
///
/// Being signed out does not delete anything: a login can end by itself while
/// entries are still waiting to upload. Data goes only when the user logs out
/// on purpose ([clear]) or another user takes over the phone ([open]).
class LocalAccount {
  final PowerSyncDatabase _db;
  final SharedPreferences _prefs;
  final PowerSyncBackendConnector Function() _connector;

  /// Deletes the photo files, which are kept outside the database.
  final Future<void> Function() _deletePhotos;

  LocalAccount(this._db, this._prefs, this._connector, this._deletePhotos);

  static const _ownerKey = 'local_data_owner';

  String? _openUserId;
  Future<void> _last = Future.value();

  /// The user whose data is on this phone, even while signed out.
  String? get owner => _prefs.getString(_ownerKey);

  /// Whether this user may upload what is on this phone. Stops one user's
  /// entries from being saved under another user's login.
  bool isOpenFor(String? userId) => userId != null && userId == _openUserId;

  /// Starts syncing for [userId]. Returns the previous user's unsaved data,
  /// and does nothing else, if that would be lost. Pass [discardOther] to
  /// delete it.
  Future<UnsavedData?> open(String userId, {bool discardOther = false}) {
    return _oneAtATime(() async {
      if (_openUserId == userId) return null;

      if (owner != null && owner != userId) {
        _openUserId = null;
        await _db.disconnect();
        final left = await unsaved();
        if (!left.isEmpty && !discardOther) return left;
        await _deleteAll();
      }

      await _prefs.setString(_ownerKey, userId);
      _openUserId = userId;
      await _db.connect(connector: _connector());
      return null;
    });
  }

  /// Stops syncing but keeps the data, for when the login ended.
  Future<void> close() => _oneAtATime(() async {
        _openUserId = null;
        await _db.disconnect();
      });

  /// Deletes everything on this phone, saved online or not.
  Future<void> clear() => _oneAtATime(() async {
        _openUserId = null;
        await _deleteAll();
        await _prefs.remove(_ownerKey);
      });

  Future<void> _deleteAll() async {
    await _db.disconnectAndClear();
    try {
      await _deletePhotos();
    } catch (e) {
      debugPrint('Could not delete photos from this phone: $e');
    }
  }

  Future<UnsavedData> unsaved() async {
    final waiting = await _db.getAll('SELECT data FROM ps_crud');
    final refused = await _db
        .getAll('SELECT table_name, row_id, data FROM rejected_changes');
    final photos = await _db.get(
      'SELECT count(*) AS n FROM attachments_queue WHERE state = ?',
      [AttachmentState.queuedUpload.index],
    );

    final entries = <String>{};
    void add(String table, String id, Object? data) {
      final entry = table == 'jewelry_items'
          ? id
          : (data as Map<String, dynamic>?)?['jewelry_item_id'] as String?;
      if (entry != null) entries.add(entry);
    }

    for (final row in waiting) {
      final change = jsonDecode(row['data'] as String) as Map<String, dynamic>;
      add(change['type'] as String, change['id'] as String, change['data']);
    }
    for (final row in refused) {
      add(row['table_name'] as String, row['row_id'] as String,
          jsonDecode(row['data'] as String));
    }

    final photoCount = photos['n'] as int;
    return UnsavedData._(
      entries.length,
      photoCount,
      waiting.isNotEmpty || photoCount > 0,
      waiting.isNotEmpty || refused.isNotEmpty,
    );
  }

  /// Gives waiting changes up to [timeout] to upload, and photos of deleted
  /// entries to be removed online. Returns what is left to upload. [retryPhotos] is called to nudge the photo queue.
  Future<UnsavedData> finishUploads({
    required void Function() retryPhotos,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final clock = Stopwatch()..start();
    var left = await unsaved();
    if (left.photos > 0 || await _deletingPhotos()) retryPhotos();
    while ((left.canUpload || await _deletingPhotos()) &&
        clock.elapsed < timeout) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      left = await unsaved();
    }
    return left;
  }

  Future<bool> _deletingPhotos() async =>
      await _db.getOptional(
        'SELECT 1 FROM attachments_queue WHERE state = ? LIMIT 1',
        [AttachmentState.queuedDelete.index],
      ) !=
      null;

  Future<T> _oneAtATime<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }
}
