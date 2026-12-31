import 'package:flutter/material.dart';
import 'package:jevvels/features/dashboard/widgets/gold_card.dart';
import 'package:jevvels/features/dashboard/widgets/trading_view_card.dart';
import 'package:jevvels/features/dashboard/widgets/portfolio_card.dart';
import 'package:jevvels/features/dashboard/widgets/rejected_changes_card.dart';
import 'package:jevvels/features/entries/pages/new_entry_page.dart';
import 'package:jevvels/features/entries/pages/bills_page.dart';
import 'package:jevvels/features/entries/pages/items_page.dart';
import 'package:jevvels/features/metals/pages/metals_page.dart';
import 'package:jevvels/features/settings/pages/settings_page.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:jevvels/core/ui/ui.dart';

class Dashboard extends StatefulWidget {
  /// False for the preview shown before logging in.
  final bool loggedIn;

  const Dashboard({super.key, this.loggedIn = true});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final PageController _controller = PageController(viewportFraction: 0.98);
  Key _cardsKey = UniqueKey();

  Future<void> _refreshDashboard() async {
    setState(() {
      _cardsKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: JevNavBar(
        current: JevTab.home,
        onSelected: (tab) => Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => tab == JevTab.addEntry
                ? const JewelryFormPage()
                : const Settings(),
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshDashboard,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              children: [
                // App bar
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 30, vertical: 30),
                  child: Row(
                    children: [
                      Text('Your', style: context.jevText.pageTitle),
                      const SizedBox(width: 8),
                      Text(
                        'Portfolio',
                        style: context.jevText.display
                            .copyWith(color: context.jevColors.accentText),
                      ),
                    ],
                  ),
                ),

                const RejectedChangesCard(),

                // Cards
                SizedBox(
                  height: 320,
                  child: PageView(
                    controller: _controller,
                    key: _cardsKey,
                    scrollDirection: Axis.horizontal,
                    children: [
                      if (widget.loggedIn)
                        const PortfolioCard()
                      else
                        const JevEmptyState('Log in to see your portfolio'),
                      const GoldPriceCard(),
                      const TradingViewCard(),
                    ],
                  ),
                ),

                const SizedBox(height: 15),

                // Indicator + Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      icon:
                          Icon(Icons.arrow_back_ios, color: context.jevColors.text),
                      onPressed: () {
                        _controller.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                    ),
                    SmoothPageIndicator(
                      controller: _controller,
                      count: 3,
                      effect: WormEffect(
                        dotColor: context.jevColors.textMuted,
                        activeDotColor: context.jevColors.accent,
                        dotHeight: 10,
                        dotWidth: 10,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.arrow_forward_ios,
                          color: context.jevColors.text),
                      onPressed: () {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                // Quick actions (Bills / Items / Metals)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15.0),
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final allowWrap = c.maxWidth < 360;
                      final spacing = 12.0;

                      if (allowWrap) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6.0),
                          child: Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            alignment: WrapAlignment.spaceAround,
                            children: [
                              JevIconTile(
                                iconPath: 'assets/icons/bill.png',
                                label: 'Bills',
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) =>
                                            const BillsPage()),
                                  );
                                },
                              ),
                              JevIconTile(
                                iconPath: 'assets/icons/items.png',
                                label: 'Items',
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) =>
                                            const ItemsPage()),
                                  );
                                },
                              ),
                              JevIconTile(
                                iconPath: 'assets/icons/gold.png',
                                label: 'Metals',
                                onPressed: () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                        builder: (context) =>
                                            const MetalsPage()),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          JevIconTile(
                            iconPath: 'assets/icons/bill.png',
                            label: 'Bills',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const BillsPage()),
                              );
                            },
                          ),
                          JevIconTile(
                            iconPath: 'assets/icons/items.png',
                            label: 'Items',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const ItemsPage()),
                              );
                            },
                          ),
                          JevIconTile(
                            iconPath: 'assets/icons/gold.png',
                            label: 'Metals',
                            onPressed: () {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                    builder: (context) => const MetalsPage()),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
