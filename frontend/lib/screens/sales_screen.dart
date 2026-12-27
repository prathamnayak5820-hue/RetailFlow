import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key, required this.refreshBus});
  final RefreshBus refreshBus;
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  late Future<List<Product>> productsFuture;
  late Future<List<Map<String, dynamic>>> salesFuture;
  final Map<int, int> quantities = {};
  bool isSubmitting = false;
  bool showHistory = false;
  final TextEditingController _searchController = TextEditingController();
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    productsFuture = ApiService.getProducts();
    widget.refreshBus.addListener(_onStoreChange);
  }

  @override
  void didUpdateWidget(covariant SalesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshBus != widget.refreshBus) {
      oldWidget.refreshBus.removeListener(_onStoreChange);
      widget.refreshBus.addListener(_onStoreChange);
    }
  }

  @override
  void dispose() {
    widget.refreshBus.removeListener(_onStoreChange);
    _searchController.dispose();
    super.dispose();
  }

  void _onStoreChange() => setState(() {
    productsFuture = ApiService.getProducts();
    if (showHistory) salesFuture = ApiService.getSales();
  });

  void refresh() {
    AppFeedback.tap();
    setState(() {
      productsFuture = ApiService.getProducts();
      if (showHistory) salesFuture = ApiService.getSales();
    });
  }

  void _selectView(bool history) {
    if (isSubmitting || showHistory == history) return;
    AppFeedback.tap();
    setState(() {
      showHistory = history;
      if (history) salesFuture = ApiService.getSales();
    });
  }

  void updateQuantity(Product product, int change) {
    if (isSubmitting) return;
    final next = (quantities[product.id] ?? 0) + change;
    if (next < 0 || next > product.stock) return;
    AppFeedback.tap();
    setState(() {
      if (next == 0) {
        quantities.remove(product.id);
      } else {
        quantities[product.id] = next;
      }
    });
  }

  void _clearCart() {
    if (quantities.isEmpty || isSubmitting) return;
    AppFeedback.tap();
    setState(quantities.clear);
  }

  Future<void> completeSale(List<Product> products) async {
    if (quantities.isEmpty || isSubmitting) return;
    AppFeedback.confirm();
    setState(() => isSubmitting = true);
    try {
      final result = await ApiService.createSale(
        items: quantities.entries
            .map((e) => {'product_id': e.key, 'quantity': e.value})
            .toList(),
      );
      if (!mounted) return;
      setState(() {
        quantities.clear();
        productsFuture = ApiService.getProducts();
        if (showHistory) salesFuture = ApiService.getSales();
        isSubmitting = false;
      });
      widget.refreshBus.notifyChanged();
      AppFeedback.showSuccess(
        context,
        'Sale recorded · ₹${result['total_amount']}',
        action: SnackBarAction(
          label: 'View history',
          textColor: Colors.white,
          onPressed: () {
            if (mounted) _selectView(true);
          },
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => isSubmitting = false);
      AppFeedback.showError(context, 'Sale failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 380;
    return Scaffold(
      backgroundColor: AppTokens.background,
      appBar: AppBar(
        title: const Text(
          'Sales',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh sales',
            onPressed: isSubmitting ? null : refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              narrow ? 12 : AppTokens.pagePadding,
              6,
              narrow ? 12 : AppTokens.pagePadding,
              10,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    label: const Text(
                      'New sale',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    icon: narrow
                        ? null
                        : const Icon(Icons.point_of_sale_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: true,
                    label: const Text(
                      'History',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    icon: narrow
                        ? null
                        : const Icon(Icons.history_rounded, size: 18),
                  ),
                ],
                selected: {showHistory},
                onSelectionChanged: isSubmitting
                    ? null
                    : (values) => _selectView(values.first),
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.resolve(context, AppMotion.fast),
              switchInCurve: AppMotion.curve,
              child: KeyedSubtree(
                key: ValueKey(showHistory),
                child: showHistory ? _history() : _checkout(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkout() => FutureBuilder<List<Product>>(
    future: productsFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _error(
          'Unable to load products',
          snapshot.error.toString(),
          refresh,
        );
      }
      final products = snapshot.data ?? <Product>[];
      final selectedCount = quantities.values.fold<int>(
        0,
        (sum, value) => sum + value,
      );
      final total = products.fold<double>(
        0,
        (sum, p) => sum + p.price * (quantities[p.id] ?? 0),
      );
      final filteredProducts = products.where((product) {
        return product.name.toLowerCase().contains(
          searchQuery.trim().toLowerCase(),
        );
      }).toList();
      return Column(
        children: [
          Expanded(
            child: products.isEmpty
                ? _empty(
                    'No products yet',
                    'Add products to your inventory before making a sale.',
                  )
                : RefreshIndicator(
                    onRefresh: () async => refresh(),
                    child: ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.pagePadding,
                        4,
                        AppTokens.pagePadding,
                        18,
                      ),
                      children: [
                        SectionHeader(
                          title: 'Build a sale',
                          subtitle:
                              'Find products and add quantities to the bill.',
                          trailing: selectedCount == 0
                              ? null
                              : TextButton.icon(
                                  onPressed: isSubmitting ? null : _clearCart,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Clear cart'),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    foregroundColor: AppTokens.error,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          decoration: BoxDecoration(
                            color: AppTokens.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTokens.border),
                          ),
                          child: TextField(
                            controller: _searchController,
                            enabled: !isSubmitting,
                            onChanged: (value) =>
                                setState(() => searchQuery = value),
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Search products by name',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 21,
                              ),
                              suffixIcon: searchQuery.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => searchQuery = '');
                                      },
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                    ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              searchQuery.isEmpty
                                  ? '${products.length} products'
                                  : '${filteredProducts.length} results',
                              style: const TextStyle(
                                color: AppTokens.inkMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            if (selectedCount > 0)
                              StatusPill(
                                label: '$selectedCount in cart',
                                icon: Icons.shopping_cart_outlined,
                                foreground: AppTokens.indigo,
                                background: AppTokens.indigoSoft,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (filteredProducts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 34),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 34,
                                    color: AppTokens.inkSubtle,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'No matching products',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTokens.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Try a different product name.',
                                    style: TextStyle(
                                      color: AppTokens.inkMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...filteredProducts.map(
                            (product) => _SaleProductCard(
                              product: product,
                              quantity: quantities[product.id] ?? 0,
                              disabled: isSubmitting,
                              onAdd: () => updateQuantity(product, 1),
                              onRemove: () => updateQuantity(product, -1),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTokens.surface,
              border: const Border(top: BorderSide(color: AppTokens.border)),
              boxShadow: AppTokens.barShadow,
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.pagePadding,
                  12,
                  AppTokens.pagePadding,
                  14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Sale total',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppTokens.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                '$selectedCount items selected',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTokens.inkMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Semantics(
                            liveRegion: true,
                            label:
                                'Sale total rupees ${total.toStringAsFixed(2)}',
                            child: AnimatedSwitcher(
                              duration: AppMotion.resolve(
                                context,
                                AppMotion.fast,
                              ),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                              child: FittedBox(
                                key: ValueKey(total.toStringAsFixed(2)),
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '₹${total.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    color: AppTokens.navy,
                                    letterSpacing: -0.4,
                                    fontFeatures: AppTokens.tabularFigures,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: selectedCount == 0 || isSubmitting
                            ? null
                            : () => completeSale(products),
                        icon: isSubmitting
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 19,
                              ),
                        label: Text(
                          isSubmitting ? 'Saving sale…' : 'Complete sale',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTokens.navy,
                          disabledBackgroundColor: isSubmitting
                              ? AppTokens.navyLight
                              : AppTokens.surfaceMuted,
                          disabledForegroundColor: isSubmitting
                              ? Colors.white
                              : AppTokens.inkSubtle,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _history() => FutureBuilder<List<Map<String, dynamic>>>(
    future: salesFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _error(
          'Unable to load sales history',
          snapshot.error.toString(),
          refresh,
        );
      }
      final sales = snapshot.data ?? [];
      if (sales.isEmpty) {
        return _empty('No sales recorded', 'Completed sales will appear here.');
      }
      return RefreshIndicator(
        onRefresh: () async => refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.pagePadding,
            4,
            AppTokens.pagePadding,
            24,
          ),
          children: [
            SectionHeader(
              title: 'Recent sales',
              subtitle: 'Latest completed transactions',
              trailing: StatusPill(
                label: '${sales.length}',
                foreground: AppTokens.navy,
                background: AppTokens.indigoSoft,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: AppTokens.surfaceCard(),
              child: Column(
                children: [
                  for (final entry in sales.indexed) ...[
                    if (entry.$1 > 0) const Divider(indent: 62, endIndent: 14),
                    _SaleHistoryRow(sale: entry.$2),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _empty(String title, String detail) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTokens.indigoSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 28,
              color: AppTokens.indigo,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppTokens.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12.5),
          ),
        ],
      ),
    ),
  );

  Widget _error(String title, String detail, VoidCallback retry) => Center(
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
            title,
            style: const TextStyle(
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
            onPressed: retry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

String _date(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return 'Date unavailable';
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String _amount(dynamic value) {
  final parsed = double.tryParse(value?.toString() ?? '');
  if (parsed == null) return value?.toString() ?? '0.00';
  return parsed.toStringAsFixed(2);
}

class _SaleHistoryRow extends StatelessWidget {
  const _SaleHistoryRow({required this.sale});
  final Map<String, dynamic> sale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTokens.indigoSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              color: AppTokens.indigo,
              size: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sale #${sale['id']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppTokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _date(sale['created_at']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTokens.inkMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '₹${_amount(sale['total_amount'])}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: AppTokens.navy,
              fontFeatures: AppTokens.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleProductCard extends StatelessWidget {
  const _SaleProductCard({
    required this.product,
    required this.quantity,
    required this.disabled,
    required this.onAdd,
    required this.onRemove,
  });

  final Product product;
  final int quantity;
  final bool disabled;
  final VoidCallback onAdd, onRemove;

  @override
  Widget build(BuildContext context) {
    final selected = quantity > 0;
    final outOfStock = product.stock <= 0;
    final lowStock = !outOfStock && product.stock <= product.lowStockLimit;
    final lineTotal = product.price * quantity;
    final canAdd = !disabled && quantity < product.stock;

    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.fast),
      curve: AppMotion.curve,
      margin: const EdgeInsets.only(bottom: 9),
      decoration: AppTokens.surfaceCard(
        radius: 15,
        color: selected ? const Color(0xFFF5F6FF) : AppTokens.surface,
        borderColor: selected
            ? AppTokens.indigoBorder
            : outOfStock
            ? const Color(0xFFF3C5C1)
            : AppTokens.border,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canAdd ? onAdd : null,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTokens.indigoSoft
                        : outOfStock
                        ? AppTokens.errorSoft
                        : AppTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    outOfStock
                        ? Icons.remove_shopping_cart_outlined
                        : selected
                        ? Icons.check_rounded
                        : Icons.shopping_bag_outlined,
                    color: outOfStock ? AppTokens.error : AppTokens.indigo,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '₹${product.price.toStringAsFixed(2)} each',
                        style: const TextStyle(
                          color: AppTokens.inkSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppTokens.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 5),
                      StatusPill(
                        label: outOfStock
                            ? 'Out of stock'
                            : '${product.stock} available',
                        icon: outOfStock
                            ? Icons.block_rounded
                            : lowStock
                            ? Icons.warning_amber_rounded
                            : Icons.inventory_2_outlined,
                        foreground: outOfStock
                            ? AppTokens.error
                            : lowStock
                            ? AppTokens.warning
                            : AppTokens.inkSecondary,
                        background: outOfStock
                            ? AppTokens.errorSoft
                            : lowStock
                            ? AppTokens.warningSoft
                            : AppTokens.surfaceMuted,
                      ),
                      if (selected) ...[
                        const SizedBox(height: 5),
                        Text(
                          'Subtotal  ₹${lineTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: AppTokens.indigo,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? AppTokens.indigoBorder
                          : AppTokens.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _QuantityButton(
                        tooltip: 'Remove one',
                        semanticLabel: 'Remove one ${product.name}',
                        icon: Icons.remove_rounded,
                        onPressed: disabled || quantity == 0 ? null : onRemove,
                      ),
                      SizedBox(
                        width: 29,
                        child: Center(
                          child: Text(
                            '$quantity',
                            style: TextStyle(
                              color: selected
                                  ? AppTokens.indigo
                                  : AppTokens.inkPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              fontFeatures: AppTokens.tabularFigures,
                            ),
                          ),
                        ),
                      ),
                      _QuantityButton(
                        tooltip: 'Add one',
                        semanticLabel: 'Add one ${product.name}',
                        icon: Icons.add_rounded,
                        onPressed: canAdd ? onAdd : null,
                        primary: true,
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
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({
    required this.tooltip,
    required this.semanticLabel,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });
  final String tooltip;
  final String semanticLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      label: semanticLabel,
      button: true,
      enabled: enabled,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        style: IconButton.styleFrom(
          backgroundColor: primary && enabled
              ? AppTokens.navy
              : AppTokens.surfaceMuted,
          disabledBackgroundColor: AppTokens.surfaceSubtle,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        icon: Icon(
          icon,
          size: 18,
          color: !enabled
              ? const Color(0xFFB4BCCB)
              : primary
              ? Colors.white
              : AppTokens.navy,
        ),
      ),
    );
  }
}
