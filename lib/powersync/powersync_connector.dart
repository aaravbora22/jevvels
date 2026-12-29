import 'package:flutter/foundation.dart' show debugPrint, protected;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:powersync/powersync.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

import 'package:jevvels/powersync/local_account.dart';
import 'package:jevvels/powersync/rejected_changes.dart';
import 'package:jevvels/powersync/schema.dart';

late final PowerSyncDatabase db;

/// Postgres response codes that cannot recover from by retrying.
final List<RegExp> fatalResponseCodes = [
  RegExp(r'^22...$'),
  RegExp(r'^23...$'),
  RegExp(r'^42501$'),
];

class MyBackendConnector extends PowerSyncBackendConnector {
  Future<void>? _refreshFuture;
  final PowerSyncDatabase db;

  MyBackendConnector(this.db);

  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    // Wait for any in-progress refresh
    await _refreshFuture;

    final session = Supabase.instance.client.auth.currentSession;
    final jwt = session?.accessToken;
    // Another user can be logged in for a moment, before their account is
    // opened. Their entries must not sync into this user's data.
    if (jwt == null || !localAccount.isOpenFor(session?.user.id)) {
      return null;
    }

    // POWERSYNC_ENDPOINT is already loaded in main.dart via dotenv
    final endpoint = dotenv.env['POWERSYNC_ENDPOINT'] ??
    'https://687b42e9084dcafd4bbe2461.powersync.journeyapps.com/sync';

    return PowerSyncCredentials(
      endpoint: endpoint,
      token: jwt,
    );
  }

  @override
  void invalidateCredentials() {
    // Never sign out here: this also fails when the connection is slow or
    // gone. If the login really ended, Supabase reports that by itself.
    _refreshFuture = Supabase.instance.client.auth
        .refreshSession()
        .timeout(const Duration(seconds: 5))
        .then<void>((_) {})
        .catchError((Object e) {
      debugPrint('Could not renew the login yet: $e');
    });
  }

  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    final transaction = await database.getNextCrudTransaction();
    if (transaction == null) return;

    for (final op in transaction.crud) {
      try {
        await sendChange(op);
      } on PostgrestException catch (e) {
        final code = e.code;
        if (code == null || !fatalResponseCodes.any((re) => re.hasMatch(code))) {
          rethrow; // Temporary problem: PowerSync tries again later
        }
        // Retrying can't help, and would block every later change. Set this
        // one aside for the user and carry on with the rest. A refused delete
        // loses nothing: the row simply syncs back.
        if (op.op != UpdateType.delete) {
          await RejectedChange.save(database, op, code);
        }
      }
    }

    await transaction.complete();
  }

  /// Sends one local change to Supabase.
  @protected
  Future<void> sendChange(CrudEntry op) async {
    final client = Supabase.instance.client;
    if (!localAccount.isOpenFor(client.auth.currentSession?.user.id)) {
      // Signed-out requests are refused, which would look like a bad change,
      // and another user must not upload this user's entries
      throw StateError('Not signed in; upload postponed');
    }

    final table = client.rest.from(op.table);
    switch (op.op) {
      case UpdateType.put:
        try {
          await table.upsert({...op.opData!, 'id': op.id});
        } on PostgrestException catch (e) {
          // Sent before but the reply got lost: tables without an update rule
          // refuse the second attempt, though the row is already there.
          if (e.code != '42501' || !await _exists(op)) rethrow;
        }
      case UpdateType.patch:
        await table.update(op.opData!).eq('id', op.id);
      case UpdateType.delete:
        await table.delete().eq('id', op.id);
    }
  }

  Future<bool> _exists(CrudEntry op) async {
    final rows = await Supabase.instance.client.rest
        .from(op.table)
        .select('id')
        .eq('id', op.id);
    return rows.isNotEmpty;
  }
}

Future<String> getDatabasePath() async {
  final dir = await getApplicationSupportDirectory();
  return join(dir.path, 'powersync-VOOO.db');
}

Future<void> openPowerSyncDatabase() async {
  db = PowerSyncDatabase(
    schema: schema,
    path: await getDatabasePath(),
  );
  await db.initialize();
}
