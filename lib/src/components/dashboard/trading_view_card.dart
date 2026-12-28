import 'package:flutter/material.dart';
import 'package:jevvels/api/tradingview_widget.dart';
import 'package:jevvels/ui/ui.dart';

class TradingViewCard extends StatelessWidget {
  const TradingViewCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const JevGoldCard(
      padding: EdgeInsets.all(10),
      child: ClipRRect(
        borderRadius: BorderRadius.all(Radius.circular(15)),
        child: TradingViewWebView(),
      ),
    );
  }
}
