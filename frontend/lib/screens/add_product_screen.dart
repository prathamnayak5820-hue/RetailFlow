import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../theme/app_tokens.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, this.product});
  final Product? product;

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final categoryController = TextEditingController();
  final priceController = TextEditingController();
  final costPriceController = TextEditingController();
  final stockController = TextEditingController();
  final limitController = TextEditingController(text: '5');

  final nameFocus = FocusNode();
  final categoryFocus = FocusNode();
  final priceFocus = FocusNode();
  final costFocus = FocusNode();
  final stockFocus = FocusNode();
  final limitFocus = FocusNode();

  bool isLoading = false;
  bool _submittedOnce = false;

  bool get isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    if (product != null) {
      nameController.text = product.name;
      categoryController.text = product.category;
      priceController.text = product.price.toStringAsFixed(2);
      costPriceController.text = product.costPrice.toStringAsFixed(2);
      stockController.text = product.stock.toString();
      limitController.text = product.lowStockLimit.toString();
    }
  }

  Future<void> saveProduct() async {
    if (isLoading) return;
    if (!_submittedOnce) {
      setState(() => _submittedOnce = true);
    }
    if (!_formKey.currentState!.validate()) {
      AppFeedback.tap();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    AppFeedback.confirm();
    setState(() => isLoading = true);

    try {
      final name = nameController.text.trim();
      final category = categoryController.text.trim();
      final price = double.parse(priceController.text.trim());
      final costPrice = double.parse(costPriceController.text.trim());
      final stock = int.parse(stockController.text.trim());
      final lowStockLimit = int.parse(limitController.text.trim());
      if (isEditing) {
        await ApiService.updateProduct(
          id: widget.product!.id,
          name: name,
          category: category,
          price: price,
          costPrice: costPrice,
          stock: stock,
          lowStockLimit: lowStockLimit,
        );
      } else {
        await ApiService.createProduct(
          name: name,
          category: category,
          price: price,
          costPrice: costPrice,
          stock: stock,
          lowStockLimit: lowStockLimit,
        );
      }

      if (!mounted) return;

      AppFeedback.showSuccess(
        context,
        isEditing
            ? 'Product updated successfully!'
            : 'Product added successfully!',
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      AppFeedback.showError(
        context,
        'Could not ${isEditing ? 'update' : 'add'} product: $e',
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  String? validateText(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $label';
    }
    return null;
  }

  String? validatePrice(
    String? value,
    String label, {
    bool mustBePositive = false,
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $label';
    }

    final number = double.tryParse(value.trim());

    if (number == null ||
        !number.isFinite ||
        number < 0 ||
        (mustBePositive && number <= 0)) {
      return mustBePositive
          ? 'Enter an amount greater than 0'
          : 'Enter a valid non-negative amount';
    }

    return null;
  }

  String? validateInteger(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter $label';
    }

    final number = int.tryParse(value.trim());

    if (number == null || number < 0) {
      return 'Enter a valid whole number';
    }

    return null;
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    FocusNode? nextFocus,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
    String? prefix,
    bool submitOnDone = false,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      enabled: !isLoading,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      validator: validator,
      onFieldSubmitted: (_) {
        if (submitOnDone) {
          saveProduct();
        } else if (nextFocus != null) {
          nextFocus.requestFocus();
        }
      },
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppTokens.indigo, size: 20),
        prefixText: prefix,
        fillColor: AppTokens.surfaceSubtle,
      ),
    );
  }

  Widget _responsivePair({
    required double maxWidth,
    required bool largeText,
    required Widget first,
    required Widget second,
  }) {
    if (maxWidth >= 340 && !largeText) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 12),
          Expanded(child: second),
        ],
      );
    }
    return Column(children: [first, const SizedBox(height: 14), second]);
  }

  @override
  void dispose() {
    nameController.dispose();
    categoryController.dispose();
    priceController.dispose();
    costPriceController.dispose();
    stockController.dispose();
    limitController.dispose();
    nameFocus.dispose();
    categoryFocus.dispose();
    priceFocus.dispose();
    costFocus.dispose();
    stockFocus.dispose();
    limitFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 16;
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: AppTokens.background,
        appBar: AppBar(
          title: Text(
            isEditing ? 'Edit Product' : 'Add Product',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final innerWidth =
                constraints.maxWidth - (AppTokens.pagePadding * 2) - 28;
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppTokens.pagePadding,
                8,
                AppTokens.pagePadding,
                28,
              ),
              child: Form(
                key: _formKey,
                autovalidateMode: _submittedOnce
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEditing
                          ? 'Update product details'
                          : 'Product Information',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isEditing
                          ? 'Save changes to this inventory item.'
                          : 'Enter the details to add a product to your inventory.',
                      style: const TextStyle(
                        color: AppTokens.inkMuted,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      icon: Icons.label_outline_rounded,
                      title: 'Basic details',
                      child: Column(
                        children: [
                          _buildField(
                            label: 'Product Name',
                            controller: nameController,
                            focusNode: nameFocus,
                            nextFocus: categoryFocus,
                            icon: Icons.inventory_2_outlined,
                            textCapitalization: TextCapitalization.words,
                            validator: (v) => validateText(v, 'product name'),
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            label: 'Category',
                            controller: categoryController,
                            focusNode: categoryFocus,
                            nextFocus: priceFocus,
                            icon: Icons.category_outlined,
                            textCapitalization: TextCapitalization.words,
                            validator: (v) => validateText(v, 'category'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SectionCard(
                      icon: Icons.payments_outlined,
                      title: 'Pricing',
                      child: _responsivePair(
                        maxWidth: innerWidth,
                        largeText: largeText,
                        first: _buildField(
                          label: 'Selling Price',
                          controller: priceController,
                          focusNode: priceFocus,
                          nextFocus: costFocus,
                          icon: Icons.currency_rupee_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) => validatePrice(
                            v,
                            'selling price',
                            mustBePositive: true,
                          ),
                        ),
                        second: _buildField(
                          label: 'Purchase Price',
                          controller: costPriceController,
                          focusNode: costFocus,
                          nextFocus: stockFocus,
                          icon: Icons.shopping_bag_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) => validatePrice(v, 'purchase price'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SectionCard(
                      icon: Icons.warehouse_outlined,
                      title: 'Stock levels',
                      child: _responsivePair(
                        maxWidth: innerWidth,
                        largeText: largeText,
                        first: _buildField(
                          label: 'Stock Quantity',
                          controller: stockController,
                          focusNode: stockFocus,
                          nextFocus: limitFocus,
                          icon: Icons.warehouse_outlined,
                          keyboardType: TextInputType.number,
                          validator: (v) =>
                              validateInteger(v, 'stock quantity'),
                        ),
                        second: _buildField(
                          label: 'Low Stock Alert Limit',
                          controller: limitController,
                          focusNode: limitFocus,
                          icon: Icons.warning_amber_outlined,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          submitOnDone: true,
                          validator: (v) =>
                              validateInteger(v, 'low stock limit'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: isLoading ? null : saveProduct,
                        icon: isLoading
                            ? const SizedBox(
                                height: 19,
                                width: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                isEditing
                                    ? Icons.check_rounded
                                    : Icons.add_rounded,
                                size: 20,
                              ),
                        label: Text(
                          isLoading
                              ? 'Saving...'
                              : isEditing
                              ? 'Save Changes'
                              : 'Add Product',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTokens.navy,
                          disabledBackgroundColor: AppTokens.navyLight,
                          disabledForegroundColor: Colors.white,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTokens.surfaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: AppTokens.indigoSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: AppTokens.indigo),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTokens.inkPrimary,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
