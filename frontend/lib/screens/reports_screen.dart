import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.refreshBus});
  final RefreshBus refreshBus;
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<List<dynamic>> reportFuture;

  @override
  void initState() {
    super.initState();
    reportFuture = _load();
    widget.refreshBus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshBus != widget.refreshBus) {
      oldWidget.refreshBus.removeListener(_refresh);
      widget.refreshBus.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.refreshBus.removeListener(_refresh);
    super.dispose();
  }

  Future<List<dynamic>> _load() => Future.wait([
    ApiService.getDashboard(),
    ApiService.getProfitSummary(),
    ApiService.getTopProducts(),
    ApiService.getProducts(),
  ]);

  void _refresh() {
    final future = _load();
    setState(() {
      reportFuture = future;
    });
  }

  double _number(dynamic value) =>
      double.tryParse(value?.toString() ?? '') ?? 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: const Text(
        'Analytics',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh analytics',
          onPressed: () {
            AppFeedback.tap();
            _refresh();
          },
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<List<dynamic>>(
      future: reportFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return _error(snapshot.error.toString());

        final dashboard = snapshot.data![0] as Map<String, dynamic>;
        final profit = snapshot.data![1] as Map<String, dynamic>;
        final top = snapshot.data![2] as List<dynamic>;
        final products = snapshot.data![3] as List<Product>;

        final rankedProducts = _topProducts(top);
        final totalUnits = rankedProducts.fold<int>(
          0,
          (sum, item) => sum + item.unitsSold,
        );
        final health = _InventoryHealth.fromProducts(products);

        final todaySection = _PerformanceHero(
          revenue: '₹${_money(dashboard['today_revenue'])}',
          orders: int.tryParse('${dashboard['today_orders'] ?? 0}') ?? 0,
          products: int.tryParse('${dashboard['total_products'] ?? 0}') ?? 0,
          lowStock:
              int.tryParse('${dashboard['low_stock_products'] ?? 0}') ?? 0,
        );

        final profitSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Profit summary',
              subtitle: "Today's revenue, costs and net estimate",
            ),
            const SizedBox(height: 10),
            _ProfitBreakdownCard(
              revenue: _number(profit['revenue']),
              cogs: _number(profit['cost_of_goods_sold']),
              grossProfit: _number(profit['gross_profit']),
              expenses: _number(profit['expenses']),
              estimatedNetProfit: _number(profit['estimated_net_profit']),
            ),
          ],
        );

        final inventorySection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Inventory health',
              subtitle: 'Current stock status across catalog',
              trailing: StatusPill(
                label: '${health.total} SKU${health.total == 1 ? '' : 's'}',
                foreground: AppTokens.navy,
                background: AppTokens.indigoSoft,
                borderColor: AppTokens.indigoBorder,
              ),
            ),
            const SizedBox(height: 10),
            _InventoryHealthCard(health: health),
          ],
        );

        final topProductsSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Best-selling products',
              subtitle: 'Ranked by total units sold',
              trailing: rankedProducts.isEmpty
                  ? null
                  : StatusPill(
                      label: '$totalUnits units',
                      foreground: AppTokens.indigo,
                      background: AppTokens.indigoSoft,
                      borderColor: AppTokens.indigoBorder,
                    ),
            ),
            const SizedBox(height: 10),
            if (rankedProducts.isEmpty)
              _empty()
            else
              _TopProductsPanel(products: rankedProducts),
          ],
        );

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.pagePadding,
                  10,
                  AppTokens.pagePadding,
                  32,
                ),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Today's performance",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: AppTokens.inkPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Live totals from sales, products and expenses.',
                              style: TextStyle(
                                color: AppTokens.inkMuted,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const StatusPill(
                        label: 'Live',
                        icon: Icons.circle,
                        foreground: AppTokens.success,
                        background: AppTokens.successSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  todaySection,
                  const SizedBox(height: 16),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: profitSection),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              topProductsSection,
                              const SizedBox(height: 16),
                              inventorySection,
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    profitSection,
                    const SizedBox(height: 16),
                    topProductsSection,
                    const SizedBox(height: 16),
                    inventorySection,
                  ],
                ],
              );
            },
          ),
        );
      },
    ),
  );

  Widget _error(String detail) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.analytics_outlined,
              size: 28,
              color: AppTokens.inkMuted,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Unable to load analytics',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppTokens.inkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _empty() => Container(
    padding: const EdgeInsets.all(20),
    decoration: AppTokens.surfaceCard(),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTokens.indigoSoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.bar_chart_rounded,
            size: 21,
            color: AppTokens.indigo,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'No sales data available yet.',
            style: TextStyle(color: AppTokens.inkMuted, fontSize: 13),
          ),
        ),
      ],
    ),
  );

  String _money(dynamic value) => _number(value).toStringAsFixed(2);

  List<_TopProduct> _topProducts(List<dynamic> top) {
    final products = top.indexed.map((entry) {
      final (index, item) = entry;
      final units = int.tryParse(item['units_sold']?.toString() ?? '') ?? 0;
      return (index: index, name: item['product'].toString(), units: units);
    }).toList();
    products.sort((a, b) {
      final byUnits = b.units.compareTo(a.units);
      return byUnits == 0 ? a.index.compareTo(b.index) : byUnits;
    });
    final maxUnits = products.fold<int>(
      0,
      (current, product) => product.units > current ? product.units : current,
    );
    return products
        .map(
          (product) => _TopProduct(
            name: product.name,
            unitsSold: product.units,
            maxUnits: maxUnits,
          ),
        )
        .toList();
  }
}

class _PerformanceHero extends StatelessWidget {
  const _PerformanceHero({
    required this.revenue,
    required this.orders,
    required this.products,
    required this.lowStock,
  });

  final String revenue;
  final int orders;
  final int products;
  final int lowStock;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AppTokens.heroCard(),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -40,
            child: Container(
              width: 146,
              height: 146,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTokens.indigoMuted.withValues(alpha: 0.24),
              ),
            ),
          ),
          Positioned(
            left: -42,
            bottom: -54,
            child: Container(
              width: 118,
              height: 118,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.currency_rupee_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "TODAY'S REVENUE",
                            style: TextStyle(
                              color: Color(0xFFD4DDF4),
                              fontSize: 10,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            'Recorded sales revenue (UTC today)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFDCE4FF),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    revenue,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      fontFeatures: AppTokens.tabularFigures,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, box) {
                    final compact =
                        box.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(14) > 18;
                    final metrics = [
                      _HeroStat(
                        icon: Icons.receipt_long_rounded,
                        label: 'Orders',
                        value: '$orders',
                      ),
                      _HeroStat(
                        icon: Icons.inventory_2_outlined,
                        label: 'Products',
                        value: '$products',
                      ),
                      _HeroStat(
                        icon: Icons.warning_amber_rounded,
                        label: 'Low stock',
                        value: '$lowStock',
                        tint: lowStock > 0
                            ? const Color(0xFFFCD34D)
                            : Colors.white,
                      ),
                    ];
                    if (compact) {
                      return Wrap(
                        spacing: 14,
                        runSpacing: 10,
                        children: metrics,
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: metrics[0]),
                        Container(
                          width: 1,
                          height: 28,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: metrics[1],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 28,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: metrics[2],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.label,
    required this.value,
    this.tint = Colors.white,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: tint.withValues(alpha: 0.9)),
      const SizedBox(width: 6),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: tint,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                height: 1.05,
                fontFeatures: AppTokens.tabularFigures,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFD4DDF4),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ProfitBreakdownCard extends StatelessWidget {
  const _ProfitBreakdownCard({
    required this.revenue,
    required this.cogs,
    required this.grossProfit,
    required this.expenses,
    required this.estimatedNetProfit,
  });

  final double revenue;
  final double cogs;
  final double grossProfit;
  final double expenses;
  final double estimatedNetProfit;

  @override
  Widget build(BuildContext context) {
    final isLoss = estimatedNetProfit < 0;
    final positiveNet = estimatedNetProfit > 0 ? estimatedNetProfit : 0.0;
    final positiveCogs = cogs > 0 ? cogs : 0.0;
    final positiveExpenses = expenses > 0 ? expenses : 0.0;
    final barTotal = positiveCogs + positiveExpenses + positiveNet;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: AppTokens.surfaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (barTotal > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 9,
                child: Row(
                  children: [
                    if (positiveCogs > 0)
                      Expanded(
                        flex: (positiveCogs * 100).round().clamp(1, 1000000),
                        child: const ColoredBox(color: Color(0xFF94A3B8)),
                      ),
                    if (positiveExpenses > 0)
                      Expanded(
                        flex: (positiveExpenses * 100).round().clamp(
                          1,
                          1000000,
                        ),
                        child: const ColoredBox(color: Color(0xFFF59E0B)),
                      ),
                    if (positiveNet > 0)
                      Expanded(
                        flex: (positiveNet * 100).round().clamp(1, 1000000),
                        child: const ColoredBox(color: AppTokens.success),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                const _LegendDot(
                  color: Color(0xFF94A3B8),
                  label: 'Cost of goods',
                ),
                const _LegendDot(
                  color: Color(0xFFF59E0B),
                  label: 'Expenses',
                ),
                _LegendDot(
                  color: isLoss ? AppTokens.error : AppTokens.success,
                  label: isLoss ? 'Net loss' : 'Net profit',
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 4),
          ],
          _ProfitLine('Revenue', revenue),
          const Divider(),
          _ProfitLine(
            'Cost of goods sold',
            cogs,
            operatorLabel: '−',
          ),
          _ProfitLine(
            'Gross profit',
            grossProfit,
            highlight: true,
            operatorLabel: '=',
          ),
          const SizedBox(height: 6),
          _ProfitLine(
            'Expenses',
            expenses,
            operatorLabel: '−',
            neutralAccent: AppTokens.warning,
            neutralBg: AppTokens.warningSoft,
          ),
          _ProfitLine(
            'Estimated net profit',
            estimatedNetProfit,
            highlight: true,
            last: true,
            operatorLabel: '=',
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: const TextStyle(
          color: AppTokens.inkMuted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _InventoryHealth {
  const _InventoryHealth({
    required this.healthy,
    required this.low,
    required this.outOfStock,
  });

  final int healthy;
  final int low;
  final int outOfStock;
  int get total => healthy + low + outOfStock;

  factory _InventoryHealth.fromProducts(List<Product> products) {
    var healthy = 0;
    var low = 0;
    var out = 0;
    for (final product in products) {
      if (product.stock <= 0) {
        out++;
      } else if (product.stock <= product.lowStockLimit) {
        low++;
      } else {
        healthy++;
      }
    }
    return _InventoryHealth(healthy: healthy, low: low, outOfStock: out);
  }
}

class _InventoryHealthCard extends StatelessWidget {
  const _InventoryHealthCard({required this.health});
  final _InventoryHealth health;

  @override
  Widget build(BuildContext context) {
    if (health.total == 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTokens.surfaceCard(),
        child: const Row(
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 20,
              color: AppTokens.inkMuted,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'No products in inventory yet.',
                style: TextStyle(color: AppTokens.inkMuted, fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTokens.surfaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 9,
              child: Row(
                children: [
                  if (health.healthy > 0)
                    Expanded(
                      flex: health.healthy,
                      child: const ColoredBox(color: AppTokens.success),
                    ),
                  if (health.low > 0)
                    Expanded(
                      flex: health.low,
                      child: const ColoredBox(color: Color(0xFFF59E0B)),
                    ),
                  if (health.outOfStock > 0)
                    Expanded(
                      flex: health.outOfStock,
                      child: const ColoredBox(color: AppTokens.error),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final compact =
                  box.maxWidth < 290 ||
                  MediaQuery.textScalerOf(context).scale(14) > 19;
              final items = [
                _HealthTile(
                  label: 'Healthy',
                  count: health.healthy,
                  icon: Icons.check_circle_outline_rounded,
                  color: AppTokens.success,
                  softBg: AppTokens.successSoft,
                ),
                _HealthTile(
                  label: 'Low stock',
                  count: health.low,
                  icon: Icons.warning_amber_rounded,
                  color: AppTokens.warning,
                  softBg: AppTokens.warningSoft,
                ),
                _HealthTile(
                  label: 'Out of stock',
                  count: health.outOfStock,
                  icon: Icons.remove_shopping_cart_outlined,
                  color: AppTokens.error,
                  softBg: AppTokens.errorSoft,
                ),
              ];
              if (compact) {
                return Column(
                  children: [
                    items[0],
                    const SizedBox(height: 8),
                    items[1],
                    const SizedBox(height: 8),
                    items[2],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: items[0]),
                  const SizedBox(width: 8),
                  Expanded(child: items[1]),
                  const SizedBox(width: 8),
                  Expanded(child: items[2]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HealthTile extends StatelessWidget {
  const _HealthTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.softBg,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final Color softBg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '$count',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopProduct {
  const _TopProduct({
    required this.name,
    required this.unitsSold,
    required this.maxUnits,
  });
  final String name;
  final int unitsSold;
  final int maxUnits;
}

class _TopProductsPanel extends StatelessWidget {
  const _TopProductsPanel({required this.products});
  final List<_TopProduct> products;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
    decoration: AppTokens.surfaceCard(),
    child: Column(
      children: [
        for (final entry in products.indexed)
          _TopProductBar(
            rank: entry.$1 + 1,
            name: entry.$2.name,
            unitsSold: entry.$2.unitsSold,
            maxUnits: entry.$2.maxUnits,
            last: entry.$1 == products.length - 1,
          ),
      ],
    ),
  );
}

class _TopProductBar extends StatelessWidget {
  const _TopProductBar({
    required this.rank,
    required this.name,
    required this.unitsSold,
    required this.maxUnits,
    required this.last,
  });
  final int rank;
  final String name;
  final int unitsSold;
  final int maxUnits;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final fraction = maxUnits <= 0
        ? 0.0
        : (unitsSold / maxUnits).clamp(0.0, 1.0).toDouble();
    final isLeader = rank == 1;
    return Padding(
      padding: EdgeInsets.only(top: 11, bottom: last ? 6 : 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: isLeader ? AppTokens.heroGradient : null,
                  color: isLeader ? null : AppTokens.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  rank.toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: isLeader ? Colors.white : AppTokens.inkSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTokens.tabularFigures,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTokens.inkPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: '$unitsSold sold',
                foreground: isLeader ? AppTokens.indigo : AppTokens.navy,
                background: isLeader
                    ? AppTokens.indigoSoft
                    : AppTokens.surfaceMuted,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            height: 8.5,
            decoration: BoxDecoration(
              color: AppTokens.surfaceMuted,
              borderRadius: BorderRadius.circular(99),
            ),
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: fraction),
              duration: AppMotion.resolve(context, AppMotion.chart),
              curve: AppMotion.curve,
              builder: (_, value, child) =>
                  FractionallySizedBox(widthFactor: value, child: child),
              child: Container(
                decoration: BoxDecoration(
                  gradient: isLeader
                      ? const LinearGradient(
                          colors: [AppTokens.navy, AppTokens.indigo],
                        )
                      : const LinearGradient(
                          colors: [Color(0xFF6366F1), Color(0xFF93A0F4)],
                        ),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          if (!last) ...[const SizedBox(height: 11), const Divider()],
        ],
      ),
    );
  }
}

class _ProfitLine extends StatelessWidget {
  const _ProfitLine(
    this.title,
    this.value, {
    this.highlight = false,
    this.last = false,
    this.operatorLabel,
    this.neutralAccent = AppTokens.inkSecondary,
    this.neutralBg = AppTokens.surfaceMuted,
  });
  final String title;
  final double value;
  final bool highlight, last;
  final String? operatorLabel;
  final Color neutralAccent;
  final Color neutralBg;

  @override
  Widget build(BuildContext context) {
    final isNegative = value < 0;
    final semanticColor = isNegative ? AppTokens.error : AppTokens.success;
    final softBg = isNegative ? AppTokens.errorSoft : AppTokens.successSoft;
    final chipBg = isNegative ? AppTokens.errorChip : AppTokens.successChip;
    final icon = title == 'Revenue'
        ? Icons.payments_outlined
        : title == 'Cost of goods sold'
        ? Icons.inventory_2_outlined
        : title == 'Gross profit'
        ? Icons.account_balance_wallet_outlined
        : title == 'Expenses'
        ? Icons.receipt_long_outlined
        : isNegative
        ? Icons.trending_down_rounded
        : Icons.trending_up_rounded;
    final iconColor = highlight ? semanticColor : neutralAccent;

    final content = Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: highlight ? chipBg : neutralBg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            operatorLabel == null ? title : '$operatorLabel $title',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: last ? 13.5 : 13,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              color: last ? AppTokens.inkPrimary : AppTokens.inkSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '₹${value.toStringAsFixed(2)}',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: last ? 15.5 : 13.5,
              fontWeight: FontWeight.w800,
              color: highlight ? semanticColor : AppTokens.inkPrimary,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ),
      ],
    );

    if (last) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: softBg,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: isNegative
                ? const Color(0xFFF3C5C1)
                : const Color(0xFFB7E9CF),
          ),
        ),
        child: content,
      );
    }
    if (highlight) {
      return Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: softBg,
          borderRadius: BorderRadius.circular(11),
        ),
        child: content,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
      child: content,
    );
  }
}
