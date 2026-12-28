import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:jevvels/ui/ui.dart';

class GoldPriceCard extends StatefulWidget {
  const GoldPriceCard({super.key});

  @override
  State<GoldPriceCard> createState() => _GoldPriceCardState();
}

class _GoldPriceCardState extends State<GoldPriceCard> {
  Map<String, double>? metals;
  DateTime? updatedDate;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchMetals();
  }

Future<void> _fetchMetals() async {
  try {
    final data = await Supabase.instance.client
        .from('metals_cache')
        .select('metal, price_in_inr, fetched_at')
        .order('fetched_at', ascending: false);   // ← newest first

    final metalsMap = <String, double>{};

    // Pick ONLY the latest value for each metal
    for (final row in data) {
      final metal = row['metal'].toString();
      final price = (row['price_in_inr'] as num).toDouble();

      // only take first (latest) value per metal
      if (!metalsMap.containsKey(metal)) {
        metalsMap[metal] = price;
      }
    }

    final DateTime latestFetchedAt = data.isNotEmpty
        ? DateTime.parse(data.first['fetched_at'].toString())
        : DateTime.now();

    setState(() {
      metals = metalsMap;
      updatedDate = latestFetchedAt;
      _loading = false;
    });

  } catch (e) {
    setState(() {
      _error = e.toString();
      _loading = false;
    });
  }
}


  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return const JevEmptyState('Failed to load metal prices');
    }
    final onGold = context.jevColors.onAccent;
    return JevGoldCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Metal Prices (Per Gram)',
              style: context.jevText.heading.copyWith(color: onGold),
            ),
          ),
          const SizedBox(height: 10),
          _buildMetalRow('Gold', metals?['gold']),
          _buildMetalRow('Silver', metals?['silver']),
          _buildMetalRow('Platinum', metals?['platinum']),
          _buildMetalRow('Copper', metals?['copper']),
          _buildMetalRow('Zinc', metals?['zinc']),
          const Spacer(),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(
              'Updated • ${updatedDate?.toLocal().toString().split(' ')[0] ?? ''}',
              style: context.jevText.body.copyWith(color: onGold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetalRow(String label, double? value) {
    final colors = context.jevColors;
    final style = context.jevText.subtitle;
    return Row(
      children: [
        Text('$label: ', style: style.copyWith(color: colors.onAccentStrong)),
        Text(
          value != null ? value.toStringAsFixed(2) : '--',
          style: style.copyWith(color: colors.onAccent),
        ),
      ],
    );
  }
}
