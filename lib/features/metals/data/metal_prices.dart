import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef PricePoint = ({DateTime at, double price});

/// Prices of pure metal in US dollars per gram, with lower-case metal names.
class MetalPrices {
  /// How far back prices are kept, the same as on the server.
  static const window = Duration(hours: 1);

  /// Each metal's prices from the last [window], oldest first. A metal without
  /// recent ones keeps its last price.
  final Map<String, List<PricePoint>> history;

  /// When the server got the newest price.
  final DateTime updated;

  const MetalPrices._(this.history, this.updated);

  /// From `live_metal_prices` rows in any order. Null when there are none.
  static MetalPrices? fromRows(Iterable<Map<String, dynamic>> rows) {
    final byMetal = <String, Map<DateTime, double>>{};
    DateTime? updated;
    for (final row in rows) {
      final at = DateTime.parse(row['at'] as String).toLocal();
      (byMetal[row['metal'] as String] ??= {})[at] =
          (row['price_per_gram'] as num).toDouble();
      if (updated == null || at.isAfter(updated)) updated = at;
    }
    if (updated == null) return null;

    final start = updated.subtract(window);
    return MetalPrices._({
      for (final MapEntry(key: metal, value: prices) in byMetal.entries)
        metal: _since(start, [
          for (final MapEntry(key: at, value: price) in prices.entries)
            (at: at, price: price),
        ]..sort((a, b) => a.at.compareTo(b.at))),
    }, updated);
  }

  static List<PricePoint> _since(DateTime start, List<PricePoint> points) {
    final recent = [
      for (final p in points)
        if (!p.at.isBefore(start)) p,
    ];
    return recent.isEmpty ? [points.last] : recent;
  }

  /// The same rows [fromRows] reads.
  List<Map<String, dynamic>> toRows() => [
        for (final MapEntry(key: metal, value: points) in history.entries)
          for (final p in points)
            {
              'metal': metal,
              'at': p.at.toUtc().toIso8601String(),
              'price_per_gram': p.price,
            },
      ];

  /// A metal's prices from the last [range], oldest first.
  List<PricePoint> recent(String metal, Duration range) {
    final points = history[metal];
    return points == null ? const [] : _since(updated.subtract(range), points);
  }

  Map<String, double> get latest =>
      {for (final e in history.entries) e.key: e.value.last.price};
}

/// The latest metal prices, remembered on this phone for when it is offline.
/// Null until prices have been loaded once.
///
/// The server collects them (see `save_live_metal_prices` in `supabase/`), so
/// phones only ever ask Supabase.
class MetalPriceStore extends ValueNotifier<MetalPrices?> {
  /// Gets the rows newer than the given time, or the newest ones without it.
  final Future<List<Map<String, dynamic>>> Function(DateTime? after) _fetch;

  MetalPriceStore(this._fetch) : super(null);

  static final instance = MetalPriceStore((after) {
    final rows = Supabase.instance.client
        .from('live_metal_prices')
        .select('metal, at, price_per_gram');
    return (after == null
            ? rows
            : rows.gt('at', after.toUtc().toIso8601String()))
        .order('at', ascending: false)
        .limit(500); // an hour of four metals is about 484
  });

  static const _key = 'metal_prices_last_hour';

  /// How often the server gets new prices.
  static const liveInterval = Duration(seconds: 30);

  Timer? _timer;
  Future<void>? _refreshing;

  /// Whether the last [refresh] could not get prices.
  bool failed = false;

  /// Reads the remembered prices.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('metal_prices'); // older versions kept rupees there
    final saved = prefs.getString(_key);
    if (saved == null) return;
    try {
      value = MetalPrices.fromRows(
          (jsonDecode(saved) as List).cast<Map<String, dynamic>>());
    } catch (e) {
      debugPrint('Saved metal prices are unreadable: $e');
    }
  }

  /// Keeps prices current while the app is on screen.
  void keepLive() {
    void start() {
      _timer?.cancel();
      _timer = Timer.periodic(liveInterval, (_) => refresh());
      refresh();
    }

    AppLifecycleListener(onShow: start, onHide: () => _timer?.cancel());
    start();
  }

  /// Gets new prices. Keeps the current ones if that fails.
  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final old = value;
    try {
      final rows =
          await _fetch(old?.updated).timeout(const Duration(seconds: 15));
      if (rows.isNotEmpty) {
        final prices = MetalPrices.fromRows([...?old?.toRows(), ...rows])!;
        value = prices;
        await (await SharedPreferences.getInstance())
            .setString(_key, jsonEncode(prices.toRows()));
      }
      failed = value == null;
    } catch (e) {
      debugPrint('Could not get metal prices: $e');
      failed = true;
    }
    if (value == null) notifyListeners(); // so screens can say it failed
  }
}
