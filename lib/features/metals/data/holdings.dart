import 'package:flutter/material.dart';
import 'package:powersync/powersync.dart';

import 'package:jevvels/features/entries/data/live_entries.dart';
import 'package:jevvels/features/metals/data/metal_prices.dart';
import 'package:jevvels/features/metals/data/metal_values.dart';

/// The user's metals and what they paid, from the database on this phone.
class Holdings {
  final List<Map<String, dynamic>> metals;
  final double bought;
  final double makingCost;

  const Holdings(this.metals, this.bought, this.makingCost);

  Map<String, MetalTotal> totals(MetalPrices? prices) =>
      totalsByMetal(metals, prices?.latest ?? const {});

  static Future<Holdings> load(PowerSyncDatabase db) async {
    // Joined to the items to skip anything left behind by a deleted one
    final metals = await db.getAll(
      'SELECT m.jewelry_item_id, m.type, m.weight, m.karat, m.purity '
      'FROM metals m JOIN jewelry_items ji ON ji.id = m.jewelry_item_id '
      'ORDER BY m.id',
    );
    final pricing = await db.getAll(
      'SELECT p.jewelry_item_id, p.total_price, p.making_cost '
      'FROM pricing_details p '
      'JOIN jewelry_items ji ON ji.id = p.jewelry_item_id',
    );

    double number(Object? value) => (value as num?)?.toDouble() ?? 0;
    final itemWeights = <Object?, double>{};
    for (final m in metals) {
      final id = m['jewelry_item_id'];
      itemWeights[id] = (itemWeights[id] ?? 0) + number(m['weight']);
    }
    var bought = 0.0, makingCost = 0.0;
    for (final p in pricing) {
      bought += number(p['total_price']);
      // Making cost is entered per gram
      makingCost +=
          number(p['making_cost']) * (itemWeights[p['jewelry_item_id']] ?? 0);
    }
    return Holdings(metals, bought, makingCost);
  }

  /// Loads now, and again whenever an entry changes or syncs.
  static Stream<Holdings> watch(PowerSyncDatabase db) => db
      .onChange(const ['jewelry_items', 'metals', 'pricing_details'])
      .asyncMap((_) => load(db));
}

/// Builds from the user's holdings and the latest prices, online or not.
class HoldingsBuilder extends StatefulWidget {
  final Widget Function(BuildContext, Holdings, MetalPrices?) builder;

  const HoldingsBuilder({super.key, required this.builder});

  @override
  State<HoldingsBuilder> createState() => _HoldingsBuilderState();
}

class _HoldingsBuilderState extends State<HoldingsBuilder> {
  @override
  void initState() {
    super.initState();
    MetalPriceStore.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return LiveEntries(
      watch: Holdings.watch,
      isEmpty: (holdings) => holdings.metals.isEmpty,
      builder: (context, holdings) => ValueListenableBuilder(
        valueListenable: MetalPriceStore.instance,
        builder: (context, prices, _) =>
            widget.builder(context, holdings, prices),
      ),
    );
  }
}
