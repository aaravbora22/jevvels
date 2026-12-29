/// The Supabase and PowerSync projects one version of the app talks to.
///
/// The version chosen when building decides this, so Jevvels can never open
/// the prototype and Jevvels v2 can never open the live data.
class Server {
  final String supabaseUrl;
  final String powerSyncUrl;

  /// Holds SUPABASE_ANON_KEY. Kept out of git.
  final String keyFile;
  final bool isPrototype;

  const Server._({
    required this.supabaseUrl,
    required this.powerSyncUrl,
    required this.keyFile,
    required this.isPrototype,
  });

  /// `jevvels_app`, with the real users.
  static const live = Server._(
    supabaseUrl: 'https://pdktygrzzkskuhbqevdi.supabase.co',
    powerSyncUrl:
        'https://687b42e9084dcafd4bbe2461.powersync.journeyapps.com/sync',
    keyFile: '.env',
    isPrototype: false,
  );

  /// `jevvels_prototype`, for trying out changes with made-up data.
  static const prototype = Server._(
    supabaseUrl: 'https://ebstzwfjueqmyedbsxcf.supabase.co',
    powerSyncUrl:
        'https://6b337657fe1a03f6cc887444.powersync.journeyapps.com/sync',
    keyFile: '.env.v2',
    isPrototype: true,
  );

  /// [flavor] is what `flutter build --flavor` was given: `v2`, or nothing
  /// for the normal app.
  static Server forFlavor(String? flavor) => switch (flavor) {
        null || '' => live,
        'v2' => prototype,
        _ => throw ArgumentError('Unknown version of the app: $flavor'),
      };
}
