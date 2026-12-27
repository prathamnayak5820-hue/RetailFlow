import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';
import 'add_product_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, required this.refreshBus});
  final RefreshBus refreshBus;
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late Future<List<Product>> productsFuture;
  final searchController = TextEditingController();
  final Set<int> _deletingIds = {};
  bool lowOnly = false;

  @override
  void initState() {
    super.initState();
    productsFuture = ApiService.getProducts();
    widget.refreshBus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshBus != widget.refreshBus) {
      oldWidget.refreshBus.removeListener(_refresh);
      widget.refreshBus.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.refreshBus.removeListener(_refresh);
    searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    final future = ApiService.getProducts();
    setState(() {
      productsFuture = future;
    });
  }

  void _resetFilters() {
    AppFeedback.tap();
    searchController.clear();
    setState(() => lowOnly = false);
  }

  Future<void> _edit(Product? product) async {
    FocusManager.instance.primaryFocus?.unfocus();
    AppFeedback.tap();
    final saved = await Navigator.push<bool>(
      context,
      buildSmoothRoute<bool>(
        context: context,
        builder: (_) => AddProductScreen(product: product),
      ),
    );
    if (saved == true && mounted) {
      _refresh();
      widget.refreshBus.notifyChanged();
    }
  }

  Future<void> _delete(Product product) async {
    if (_deletingIds.contains(product.id)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showSmoothDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_outline_rounded, color: AppTokens.error),
            SizedBox(width: 8),
            Expanded(child: Text('Delete product?')),
          ],
        ),
        content: Text(
          'Delete ${product.name} from inventory? Products with sales history cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTokens.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    AppFeedback.confirm();
    setState(() => _deletingIds.add(product.id));
    try {
      await ApiService.deleteProduct(product.id);
      if (!mounted) return;
      AppFeedback.showSuccess(context, 'Product deleted');
      _refresh();
      widget.refreshBus.notifyChanged();
    } catch (error) {
      if (mounted) {
        AppFeedback.showError(context, 'Could not delete product: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(product.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: const Text(
        'Inventory',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh inventory',
          onPressed: () {
            AppFeedback.tap();
            _refresh();
          },
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'inventory-add-product',
      onPressed: () => _edit(null),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add product'),
    ),
    body: FutureBuilder<List<Product>>(
      future: productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) return _error(snapshot.error.toString());
        final all = snapshot.data ?? <Product>[];
        final query = searchController.text.trim().toLowerCase();
        final isFiltered = query.isNotEmpty || lowOnly;
        final shown = all
            .where(
              (p) =>
                  (!lowOnly || p.stock <= p.lowStockLimit) &&
                  (query.isEmpty ||
                      p.name.toLowerCase().contains(query) ||
                      p.category.toLowerCase().contains(query)),
            )
            .toList();
        final lowCount = all.where((p) => p.stock <= p.lowStockLimit).length;
        final outCount = all.where((p) => p.stock <= 0).length;

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppTokens.pagePadding,
              10,
              AppTokens.pagePadding,
              96,
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Product catalog',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          outCount > 0
                              ? '$lowCount low stock · $outCount out of stock'
                              : '$lowCount product${lowCount == 1 ? '' : 's'} at or below threshold',
                          style: const TextStyle(
                            color: AppTokens.inkMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _InventoryCount(value: '${all.length}', label: 'SKUs'),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: AppTokens.surfaceCard(radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      decoration: InputDecoration(
                        hintText: 'Search products or categories',
                        filled: true,
                        fillColor: AppTokens.surfaceSubtle,
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppTokens.inkMuted,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTokens.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTokens.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppTokens.indigo,
                            width: 1.5,
                          ),
                        ),
                        suffixIcon: AnimatedSwitcher(
                          duration: AppMotion.resolve(context, AppMotion.fast),
                          child: searchController.text.isEmpty
                              ? const SizedBox.shrink(key: ValueKey('empty'))
                              : IconButton(
                                  key: const ValueKey('clear'),
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    AppFeedback.tap();
                                    searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ChoiceChip(
                                label: Text('All · ${all.length}'),
                                selected: !lowOnly,
                                onSelected: (_) {
                                  if (lowOnly) {
                                    AppFeedback.tap();
                                    setState(() => lowOnly = false);
                                  }
                                },
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              FilterChip(
                                label: Text('Low stock · $lowCount'),
                                selected: lowOnly,
                                onSelected: (value) {
                                  AppFeedback.tap();
                                  setState(() => lowOnly = value);
                                },
                                avatar: Icon(
                                  lowOnly
                                      ? Icons.warning_rounded
                                      : Icons.warning_amber_rounded,
                                  size: 16,
                                  color: lowOnly
                                      ? AppTokens.warning
                                      : AppTokens.inkMuted,
                                ),
                                selectedColor: AppTokens.warningSoft,
                                checkmarkColor: AppTokens.warning,
                                side: BorderSide(
                                  color: lowOnly
                                      ? AppTokens.warningBorder
                                      : AppTokens.border,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: lowOnly
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: lowOnly
                                      ? AppTokens.warning
                                      : AppTokens.inkSecondary,
                                ),
                                showCheckmark: false,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            ],
                          ),
                          if (isFiltered)
                            Text(
                              'Showing ${shown.length} of ${all.length}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTokens.inkMuted,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                _empty(
                  isFiltered
                      ? 'No matching products'
                      : 'Your inventory is empty',
                  isFiltered
                      ? 'Try changing your search or filter.'
                      : 'Add a product to start managing stock.',
                  showReset: isFiltered,
                )
              else
                ...shown.map(
                  (product) => _ProductCard(
                    product: product,
                    isDeleting: _deletingIds.contains(product.id),
                    onEdit: () => _edit(product),
                    onDelete: () => _delete(product),
                  ),
                ),
            ],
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
              Icons.wifi_off_rounded,
              size: 28,
              color: AppTokens.inkMuted,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Could not load inventory',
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

  Widget _empty(String title, String detail, {bool showReset = false}) =>
      Container(
        padding: const EdgeInsets.all(24),
        decoration: AppTokens.surfaceCard(),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTokens.indigoSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                size: 24,
                color: AppTokens.indigo,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: AppTokens.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12.5),
            ),
            if (showReset) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                label: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      );
}

class _InventoryCount extends StatelessWidget {
  const _InventoryCount({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 52),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: AppTokens.indigoSoft,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTokens.indigoBorder),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppTokens.navy,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            height: 1.05,
            fontFeatures: AppTokens.tabularFigures,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppTokens.indigo,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ],
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });
  final Product product;
  final bool isDeleting;
  final VoidCallback onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final outOfStock = product.stock <= 0;
    final low = !outOfStock && product.stock <= product.lowStockLimit;
    final status = outOfStock
        ? 'Out of stock'
        : low
        ? 'Low stock'
        : 'In stock';
    final statusColor = outOfStock
        ? AppTokens.error
        : low
        ? AppTokens.warning
        : AppTokens.success;
    final statusSurface = outOfStock
        ? AppTokens.errorSoft
        : low
        ? AppTokens.warningSoft
        : AppTokens.successSoft;
    final statusIcon = outOfStock
        ? Icons.remove_shopping_cart_outlined
        : low
        ? Icons.warning_amber_rounded
        : Icons.check_circle_outline_rounded;

    return AnimatedOpacity(
      duration: AppMotion.resolve(context, AppMotion.fast),
      opacity: isDeleting ? 0.55 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        clipBehavior: Clip.antiAlias,
        decoration: AppTokens.surfaceCard(
          radius: 15,
          borderColor: outOfStock
              ? const Color(0xFFF3C5C1)
              : low
              ? AppTokens.warningBorder
              : AppTokens.border,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isDeleting ? null : onEdit,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (outOfStock || low)
                    Container(width: 3.5, color: statusColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                margin: const EdgeInsets.only(top: 1),
                                decoration: BoxDecoration(
                                  color: AppTokens.indigoSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.sell_outlined,
                                  color: AppTokens.indigo,
                                  size: 17,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTokens.inkPrimary,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTokens.surfaceMuted,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            product.category,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AppTokens.inkSecondary,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          'Cost ₹${product.costPrice.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            color: AppTokens.inkMuted,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            fontFeatures:
                                                AppTokens.tabularFigures,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              isDeleting
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTokens.error,
                                        ),
                                      ),
                                    )
                                  : PopupMenuButton<String>(
                                      tooltip: 'Product actions',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 44,
                                        minHeight: 44,
                                      ),
                                      onSelected: (value) {
                                        if (value == 'edit') onEdit();
                                        if (value == 'delete') onDelete();
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                              ),
                                              SizedBox(width: 8),
                                              Text('Edit product'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: AppTokens.error,
                                              ),
                                              SizedBox(width: 8),
                                              Text(
                                                'Delete product',
                                                style: TextStyle(
                                                  color: AppTokens.error,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      icon: const Icon(
                                        Icons.more_vert_rounded,
                                        size: 20,
                                        color: AppTokens.inkMuted,
                                      ),
                                    ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.only(
                              top: 8,
                              bottom: 8,
                              right: 6,
                            ),
                            child: Divider(),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    '₹${product.price.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: AppTokens.navy,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: AppTokens.tabularFigures,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusSurface,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          statusIcon,
                                          size: 14,
                                          color: statusColor,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            '${product.stock} · $status',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: statusColor,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures:
                                                  AppTokens.tabularFigures,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (low || outOfStock) ...[
                            const SizedBox(height: 5),
                            Text(
                              outOfStock
                                  ? 'Restock needed · alert limit ${product.lowStockLimit}'
                                  : 'Alert threshold: ${product.lowStockLimit} units',
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
