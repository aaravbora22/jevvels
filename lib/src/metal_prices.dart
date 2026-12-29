import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MetalPrices {
  /// Up to 10 daily prices per metal, oldest first, with lower-case names.
  final Map<String, List<double>> history;

  /// The day of the newest price, like 2026-12-28.
  final String date;

  const MetalPrices(this.history, this.date);

  /// From `metals_cache` rows, newest first. Null when there are none.
  static MetalPrices? fromRows(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return null;
    final history = <String, List<double>>{};
    for (final row in rows) {
      final prices =
          history.putIfAbsent(row['metal'].toString().toLowerCase(), () => []);
      if (prices.length < 10) {
        prices.insert(0, (row['price_in_inr'] as num).toDouble());
      }
    }
    return MetalPrices(
        history, rows.first['fetched_at'].toString().split('T').first);
  }

  factory MetalPrices.fromJson(Map<String, dynamic> json) => MetalPrices({
        for (final MapEntry(key: metal, value: prices)
            in (json['history'] as Map<String, dynamic>).entries)
          metal: [for (final p in prices as List) (p as num).toDouble()],
      }, json['date'] as String);

  Map<String, dynamic> toJson() => {'history': history, 'date': date};

  Map<String, double> get latest =>
      {for (final e in history.entries) e.key: e.value.last};
}

/// The latest metal prices, remembered on this phone for when it is offline.
/// Null until prices have been loaded once.
class MetalPriceStore extends ValueNotifier<MetalPrices?> {
  final Future<List<Map<String, dynamic>>> Function() _fetch;

  MetalPriceStore(this._fetch) : super(null);

  static final instance = MetalPriceStore(() => Supabase.instance.client
      .from('metals_cache')
      .select('metal, price_in_inr, fetched_at')
      .order('fetched_at', ascending: false));

  static const _key = 'metal_prices';

  Future<void>? _refreshing;

  /// Whether the last [refresh] failed.
  bool failed = false;

  /// Reads the remembered prices.
  Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    if (saved == null) return;
    try {
      value = MetalPrices.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Saved metal prices are unreadable: $e');
    }
  }

  /// Gets new prices. Keeps the current ones if that fails.
  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    try {
      final rows = await _fetch().timeout(const Duration(seconds: 15));
      // The nightly update briefly leaves the table empty
      final prices = MetalPrices.fromRows(rows);
      failed = prices == null;
      if (prices != null) {
        value = prices;
        await (await SharedPreferences.getInstance())
            .setString(_key, jsonEncode(prices.toJson()));
      }
    } catch (e) {
      debugPrint('Could not refresh metal prices: $e');
      failed = true;
    }
    if (value == null) notifyListeners(); // so screens can say it failed
  }
}
