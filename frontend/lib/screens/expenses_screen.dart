import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/refresh_bus.dart';
import '../theme/app_tokens.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.refreshBus});
  final RefreshBus refreshBus;
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late Future<List<Map<String, dynamic>>> expensesFuture;
  bool _isMutating = false;
  final Set<int> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    expensesFuture = ApiService.getExpenses();
    widget.refreshBus.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant ExpensesScreen oldWidget) {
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

  void _refresh() {
    final future = ApiService.getExpenses();
    setState(() {
      expensesFuture = future;
    });
  }

  Future<void> _edit({Map<String, dynamic>? expense}) async {
    if (_isMutating) return;
    AppFeedback.tap();
    final draft = await showSmoothDialog<_ExpenseDraft>(
      context: context,
      builder: (context) => _ExpenseFormDialog(expense: expense),
    );
    if (draft == null || !mounted) return;
    AppFeedback.confirm();
    setState(() => _isMutating = true);
    try {
      if (expense == null) {
        await ApiService.createExpense(
          description: draft.description,
          amount: draft.amount,
        );
      } else {
        await ApiService.updateExpense(
          id: int.parse(expense['id'].toString()),
          description: draft.description,
          amount: draft.amount,
        );
      }
      if (!mounted) return;
      _refresh();
      widget.refreshBus.notifyChanged();
      AppFeedback.showSuccess(
        context,
        expense == null ? 'Expense added' : 'Expense updated',
      );
    } catch (error) {
      if (mounted) {
        AppFeedback.showError(context, 'Could not save expense: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> expense) async {
    final id = int.parse(expense['id'].toString());
    if (_deletingIds.contains(id) || _isMutating) return;
    final confirmed = await showSmoothDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_outline_rounded, color: AppTokens.error),
            SizedBox(width: 8),
            Expanded(child: Text('Delete expense?')),
          ],
        ),
        content: Text('Delete “${expense['description']}”?'),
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
    setState(() => _deletingIds.add(id));
    try {
      await ApiService.deleteExpense(id);
      if (!mounted) return;
      _refresh();
      widget.refreshBus.notifyChanged();
      AppFeedback.showSuccess(context, 'Expense deleted');
    } catch (error) {
      if (mounted) {
        AppFeedback.showError(context, 'Could not delete expense: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _deletingIds.remove(id));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTokens.background,
    appBar: AppBar(
      title: const Text(
        'Expenses',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh expenses',
          onPressed: _isMutating
              ? null
              : () {
                  AppFeedback.tap();
                  _refresh();
                },
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'expenses-add-expense',
      onPressed: _isMutating ? null : () => _edit(),
      icon: _isMutating
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.add_rounded),
      label: Text(_isMutating ? 'Saving…' : 'Add expense'),
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: expensesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _message(
            'Unable to load expenses',
            snapshot.error.toString(),
            retry: _refresh,
          );
        }
        final expenses = snapshot.data ?? [];
        final total = expenses.fold<double>(
          0,
          (sum, item) =>
              sum + (double.tryParse(item['amount'].toString()) ?? 0),
        );

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.pagePadding,
              10,
              AppTokens.pagePadding,
              96,
            ),
            children: [
              const Text(
                'Store spending',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppTokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Recent operating expenses from your backend records.',
                style: TextStyle(color: AppTokens.inkMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: AppTokens.heroCard(),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -34,
                      child: Container(
                        width: 124,
                        height: 124,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTokens.indigoMuted.withValues(alpha: 0.22),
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
                                  Icons.account_balance_wallet_outlined,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'RECENT EXPENSE TOTAL',
                                  style: TextStyle(
                                    color: Color(0xFFD4DDF4),
                                    fontSize: 10,
                                    letterSpacing: 1.0,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '₹${total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 31,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                fontFeatures: AppTokens.tabularFigures,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${expenses.length} loaded entr${expenses.length == 1 ? 'y' : 'ies'}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: const Text(
                                  'Up to 100 most recent',
                                  style: TextStyle(
                                    color: Color(0xFFE0E7FF),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (expenses.isEmpty)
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
                          Icons.receipt_long_outlined,
                          size: 24,
                          color: AppTokens.indigo,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'No expenses recorded',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: AppTokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Add an expense to keep your store reporting up to date.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTokens.inkMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                const SectionHeader(
                  title: 'Expense log',
                  subtitle: 'Tap an entry to edit, or use the menu',
                ),
                const SizedBox(height: 10),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: AppTokens.surfaceCard(),
                  child: Column(
                    children: [
                      for (final entry in expenses.indexed) ...[
                        if (entry.$1 > 0)
                          const Divider(indent: 60, endIndent: 14),
                        _ExpenseRow(
                          expense: entry.$2,
                          isDeleting: _deletingIds.contains(
                            int.parse(entry.$2['id'].toString()),
                          ),
                          onEdit: () => _edit(expense: entry.$2),
                          onDelete: () => _delete(entry.$2),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );

  Widget _message(String title, String detail, {VoidCallback? retry}) => Center(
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
              Icons.receipt_long_outlined,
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
          const SizedBox(height: 5),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTokens.inkMuted, fontSize: 12.5),
          ),
          if (retry != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.expense,
    required this.isDeleting,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> expense;
  final bool isDeleting;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final amountText =
        '₹${(double.tryParse(expense['amount'].toString()) ?? 0).toStringAsFixed(2)}';
    final narrowScaled =
        MediaQuery.sizeOf(context).width < 340 &&
        MediaQuery.textScalerOf(context).scale(14) > 16;

    return AnimatedOpacity(
      duration: AppMotion.resolve(context, AppMotion.fast),
      opacity: isDeleting ? 0.55 : 1.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isDeleting ? null : onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 11, 4, 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    color: AppTokens.indigoSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: AppTokens.indigo,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense['description'].toString(),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.inkPrimary,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _expenseDate(expense['created_at']),
                        style: const TextStyle(
                          color: AppTokens.inkMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      if (narrowScaled) ...[
                        const SizedBox(height: 5),
                        Text(
                          amountText,
                          style: const TextStyle(
                            color: AppTokens.navy,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!narrowScaled) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      amountText,
                      style: const TextStyle(
                        color: AppTokens.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFeatures: AppTokens.tabularFigures,
                      ),
                    ),
                  ),
                ],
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
                        tooltip: 'Expense actions',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: AppTokens.inkMuted,
                        ),
                        onSelected: (v) {
                          if (v == 'edit') onEdit();
                          if (v == 'delete') onDelete();
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Edit'),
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
                                  'Delete',
                                  style: TextStyle(color: AppTokens.error),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpenseDraft {
  const _ExpenseDraft(this.description, this.amount);
  final String description;
  final double amount;
}

class _ExpenseFormDialog extends StatefulWidget {
  const _ExpenseFormDialog({this.expense});
  final Map<String, dynamic>? expense;
  @override
  State<_ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends State<_ExpenseFormDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController description;
  late final TextEditingController amount;
  final descriptionFocus = FocusNode();
  final amountFocus = FocusNode();
  bool _submittedOnce = false;

  @override
  void initState() {
    super.initState();
    description = TextEditingController(
      text: widget.expense?['description']?.toString() ?? '',
    );
    amount = TextEditingController(
      text: widget.expense?['amount']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    description.dispose();
    amount.dispose();
    descriptionFocus.dispose();
    amountFocus.dispose();
    super.dispose();
  }

  void save() {
    if (!_submittedOnce) {
      setState(() => _submittedOnce = true);
    }
    if (!formKey.currentState!.validate()) {
      AppFeedback.tap();
      return;
    }
    Navigator.pop(
      context,
      _ExpenseDraft(description.text.trim(), double.parse(amount.text.trim())),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppTokens.indigoSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
            size: 18,
            color: AppTokens.indigo,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(widget.expense == null ? 'Add expense' : 'Edit expense'),
        ),
      ],
    ),
    content: SingleChildScrollView(
      child: Form(
        key: formKey,
        autovalidateMode: _submittedOnce
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: description,
              focusNode: descriptionFocus,
              autofocus: true,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => amountFocus.requestFocus(),
              decoration: const InputDecoration(
                labelText: 'Description',
                prefixIcon: Icon(Icons.description_outlined, size: 20),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a description'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: amount,
              focusNode: amountFocus,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => save(),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
                prefixIcon: Icon(Icons.currency_rupee_rounded, size: 20),
              ),
              validator: (value) {
                final parsed = double.tryParse(value?.trim() ?? '');
                return parsed == null || !parsed.isFinite || parsed <= 0
                    ? 'Enter an amount greater than 0'
                    : null;
              },
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save')),
    ],
  );
}

String _expenseDate(dynamic raw) {
  final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
  if (date == null) return 'Date unavailable';
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
