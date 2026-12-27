import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.refreshBus,
    required this.onNavigate,
  });
  final RefreshBus refreshBus;
  final ValueChanged<int> onNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<dynamic>> dashboardFuture;

  @override
  void initState() {
    super.initState();
    dashboardFuture = _load();
    widget.refreshBus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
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
    ApiService.getProducts(),
    ApiService.getTopProducts(),
  ]);

  void _refresh() {
    final future = _load();
    setState(() {
      dashboardFuture = future;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              gradient: AppTokens.heroGradient,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 17,
            ),
          ),
          const SizedBox(width: 9),
          const Flexible(
            child: Text(
              'RetailFlow',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh dashboard',
          onPressed: () {
            AppFeedback.tap();
            _refresh();
          },
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<List<dynamic>>(
      future: dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ProblemState(
            message: 'Could not load dashboard',
            onRetry: _refresh,
          );
        }
        final data = snapshot.data!;
        final dashboard = data[0] as Map<String, dynamic>;
        final products = data[1] as List<Product>;
        final topProducts = data[2] as List<dynamic>;
        final lowProducts = products
            .where((product) => product.stock <= product.lowStockLimit)
            .toList();
        final todayOrders = dashboard['today_orders'] ?? 0;
        final totalProducts = dashboard['total_products'] ?? 0;
        final lowStockCount = dashboard['low_stock_products'] ?? 0;

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.pagePadding,
              10,
              AppTokens.pagePadding,
              28,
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
                          'Store overview',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: AppTokens.inkPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Live snapshot of sales and inventory.',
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
                    label: 'Today',
                    icon: Icons.circle,
                    foreground: AppTokens.success,
                    background: AppTokens.successSoft,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _RevenueSummary(
                value: '₹${_money(dashboard['today_revenue'])}',
                orders: todayOrders,
                onNewSale: () => widget.onNavigate(2),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 10.0;
                  final twoCols = box.maxWidth < 360;
                  final halfWidth = (box.maxWidth - gap) / 2;
                  final thirdWidth = (box.maxWidth - gap * 2) / 3;
                  final tiles = [
                    _KpiTile(
                      title: 'Orders',
                      value: '$todayOrders',
                      icon: Icons.receipt_long_rounded,
                      color: AppTokens.info,
                      softBg: AppTokens.infoSoft,
                    ),
                    _KpiTile(
                      title: 'Products',
                      value: '$totalProducts',
                      icon: Icons.inventory_2_rounded,
                      color: AppTokens.indigo,
                      softBg: AppTokens.indigoSoft,
                    ),
                    _KpiTile(
                      title: 'Low stock',
                      value: '$lowStockCount',
                      icon: Icons.warning_amber_rounded,
                      color: AppTokens.warning,
                      softBg: AppTokens.warningSoft,
                      highlight:
                          (int.tryParse('$lowStockCount') ?? 0) > 0,
                    ),
                  ];
                  if (twoCols) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            SizedBox(width: halfWidth, child: tiles[0]),
                            const SizedBox(width: gap),
                            SizedBox(width: halfWidth, child: tiles[1]),
                          ],
                        ),
                        const SizedBox(height: gap),
                        SizedBox(width: box.maxWidth, child: tiles[2]),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: thirdWidth, child: tiles[0]),
                      const SizedBox(width: gap),
                      SizedBox(width: thirdWidth, child: tiles[1]),
                      const SizedBox(width: gap),
                      SizedBox(width: thirdWidth, child: tiles[2]),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Quick actions'),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 9.0;
                  final wide = box.maxWidth >= 520;
                  final actions = [
                    _QuickActionTile(
                      title: 'New sale',
                      subtitle: 'Record order',
                      icon: Icons.point_of_sale_rounded,
                      accent: AppTokens.indigo,
                      softBg: AppTokens.indigoSoft,
                      onTap: () => widget.onNavigate(2),
                      emphasized: true,
                    ),
                    _QuickActionTile(
                      title: 'Inventory',
                      subtitle: 'Update stock',
                      icon: Icons.inventory_2_outlined,
                      accent: AppTokens.navy,
                      softBg: AppTokens.surfaceMuted,
                      onTap: () => widget.onNavigate(1),
                    ),
                    _QuickActionTile(
                      title: 'Expenses',
                      subtitle: 'Track spend',
                      icon: Icons.receipt_long_outlined,
                      accent: AppTokens.warning,
                      softBg: AppTokens.warningSoft,
                      onTap: () => widget.onNavigate(3),
                    ),
                    _QuickActionTile(
                      title: 'Analytics',
                      subtitle: 'Profit & trends',
                      icon: Icons.analytics_outlined,
                      accent: AppTokens.success,
                      softBg: AppTokens.successSoft,
                      onTap: () => widget.onNavigate(5),
                    ),
                  ];
                  final cols = wide ? 4 : 2;
                  final tileWidth = (box.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: actions
                        .map((tile) => SizedBox(width: tileWidth, child: tile))
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Stock to review',
                subtitle: lowProducts.isEmpty
                    ? null
                    : '${lowProducts.length} item${lowProducts.length == 1 ? '' : 's'} at or below threshold',
                trailing: TextButton(
                  onPressed: () => widget.onNavigate(1),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppTokens.indigo,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text(
                    'View all',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (lowProducts.isEmpty)
                const _EmptyCard(
                  icon: Icons.check_circle_outline_rounded,
                  iconColor: AppTokens.success,
                  iconBg: AppTokens.successSoft,
                  title: 'Stock levels look healthy',
                  detail: 'No products are currently at their low-stock limit.',
                )
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: AppTokens.surfaceCard(),
                  child: Column(
                    children: [
                      for (final entry in lowProducts.take(4).indexed) ...[
                        if (entry.$1 > 0)
                          const Divider(indent: 58, endIndent: 14),
                        _StockReviewRow(
                          product: entry.$2,
                          onTap: () => widget.onNavigate(1),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Best sellers',
                subtitle: topProducts.isEmpty ? null : 'Units sold today',
                trailing: topProducts.isEmpty
                    ? null
                    : TextButton(
                        onPressed: () => widget.onNavigate(5),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppTokens.indigo,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'Analytics',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              if (topProducts.isEmpty)
                const _EmptyCard(
                  icon: Icons.insights_outlined,
                  iconColor: AppTokens.indigo,
                  iconBg: AppTokens.indigoSoft,
                  title: 'No sales recorded yet',
                  detail: 'Best sellers will appear after your first sale.',
                )
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: AppTokens.surfaceCard(),
                  child: Column(
                    children: [
                      for (final entry in topProducts.take(3).indexed) ...[
                        if (entry.$1 > 0)
                          const Divider(indent: 54, endIndent: 14),
                        _BestSellerRow(
                          rank: entry.$1 + 1,
                          name: entry.$2['product'].toString(),
                          unitsSold: entry.$2['units_sold'].toString(),
                          onTap: () => widget.onNavigate(5),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

String _money(dynamic value) =>
    (double.tryParse(value?.toString() ?? '') ?? 0).toStringAsFixed(2);

class _RevenueSummary extends StatelessWidget {
  const _RevenueSummary({
    required this.value,
    required this.orders,
    required this.onNewSale,
  });

  final String value;
  final dynamic orders;
  final VoidCallback onNewSale;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: AppTokens.heroCard(),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -36,
            child: Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTokens.indigoMuted.withValues(alpha: 0.22),
              ),
            ),
          ),
          Positioned(
            right: 28,
            bottom: -48,
            child: Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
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
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.currency_rupee_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "TODAY'S REVENUE",
                            style: TextStyle(
                              color: Color(0xFFD4DDF4),
                              fontSize: 10,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '$orders recorded order${orders == 1 ? '' : 's'}',
                            style: const TextStyle(
                              color: Color(0xFFE0E7FF),
                              fontSize: 12,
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
                    value,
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
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 15,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 4),
                          const Flexible(
                            child: Text(
                              'Auto stock sync',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Color(0xFFE0E7FF),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(11),
                        child: InkWell(
                          onTap: onNewSale,
                          borderRadius: BorderRadius.circular(11),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 11 : 13,
                              vertical: 7.5,
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_shopping_cart_rounded,
                                  size: 15,
                                  color: AppTokens.navy,
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'New sale',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppTokens.navy,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.softBg,
    this.highlight = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color softBg;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: AppTokens.surfaceCard(
      radius: 16,
      borderColor: highlight ? AppTokens.warningBorder : AppTokens.border,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: softBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: highlight ? AppTokens.warning : AppTokens.inkPrimary,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTokens.inkMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.softBg,
    required this.onTap,
    this.emphasized = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color softBg;
  final VoidCallback onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppTokens.surfaceCard(
      radius: 15,
      color: emphasized ? AppTokens.indigoSoft : AppTokens.surface,
      borderColor: emphasized ? AppTokens.indigoBorder : AppTokens.border,
      elevated: !emphasized,
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: emphasized ? AppTokens.indigo : softBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: emphasized ? Colors.white : accent,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: emphasized
                            ? AppTokens.navy
                            : AppTokens.inkPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _StockReviewRow extends StatelessWidget {
  const _StockReviewRow({required this.product, required this.onTap});
  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final out = product.stock <= 0;
    final fg = out ? AppTokens.error : AppTokens.warning;
    final bg = out ? AppTokens.errorSoft : AppTokens.warningSoft;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  out
                      ? Icons.remove_shopping_cart_outlined
                      : Icons.warning_amber_rounded,
                  size: 17,
                  color: fg,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppTokens.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${product.category} · Alert at ${product.lowStockLimit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTokens.inkMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(
                label: out ? 'Out of stock' : '${product.stock} left',
                foreground: fg,
                background: bg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BestSellerRow extends StatelessWidget {
  const _BestSellerRow({
    required this.rank,
    required this.name,
    required this.unitsSold,
    required this.onTap,
  });

  final int rank;
  final String name;
  final String unitsSold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: rank == 1
                    ? AppTokens.indigoSoft
                    : AppTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(9),
                border: rank == 1
                    ? Border.all(color: AppTokens.indigoBorder)
                    : null,
              ),
              child: Text(
                '$rank',
                style: TextStyle(
                  color: rank == 1 ? AppTokens.indigo : AppTokens.inkSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFeatures: AppTokens.tabularFigures,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTokens.inkPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(
              label: '$unitsSold sold',
              foreground: rank == 1 ? AppTokens.indigo : AppTokens.navy,
              background: rank == 1
                  ? AppTokens.indigoSoft
                  : AppTokens.surfaceMuted,
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.detail,
    this.iconColor = AppTokens.inkMuted,
    this.iconBg = AppTokens.surfaceMuted,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    decoration: AppTokens.surfaceCard(),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 21, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppTokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  color: AppTokens.inkMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProblemState extends StatelessWidget {
  const _ProblemState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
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
              Icons.cloud_off_rounded,
              size: 28,
              color: AppTokens.inkMuted,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppTokens.inkPrimary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
