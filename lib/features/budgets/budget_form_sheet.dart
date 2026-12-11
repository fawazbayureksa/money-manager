import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/app_segmented_tabs.dart';
import '../../data/database/app_database.dart';

class BudgetFormSheet extends ConsumerStatefulWidget {
  const BudgetFormSheet({super.key, this.existing});

  final Budget? existing;

  @override
  ConsumerState<BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends ConsumerState<BudgetFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late bool _isOverall;
  int? _categoryId;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    final currency = ref.read(settingsProvider).currency;
    _amountCtrl = TextEditingController(
      text: b != null
          ? CurrencyFormatter.minorToInputString(b.amountMinor, currency)
          : '',
    );
    _isOverall = b == null || b.categoryId == null;
    _categoryId = b?.categoryId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final currency = ref.watch(settingsProvider).currency;
    final categoriesAsync = ref.watch(expenseCategoriesProvider);
    final categories = categoriesAsync.valueOrNull ?? [];
    final isEdit = widget.existing != null;

    if (!_isOverall && _categoryId == null && categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit Monthly Budget' : 'Set Monthly Budget',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (isEdit)
                    IconButton(
                      icon: Icon(Icons.delete_outline_rounded,
                          color: colors.expense),
                      tooltip: 'Delete budget',
                      onPressed: _delete,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (!isEdit) ...[
                AppSegmentedTabs<bool>(
                  selectedValue: _isOverall,
                  onChanged: (overall) {
                    setState(() {
                      _isOverall = overall;
                      if (!overall &&
                          _categoryId == null &&
                          categories.isNotEmpty) {
                        _categoryId = categories.first.id;
                      }
                    });
                  },
                  options: [
                    AppTabOption(
                      value: true,
                      label: 'Overall Monthly',
                      accentColor: Theme.of(context).colorScheme.primary,
                      softColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.14),
                    ),
                    AppTabOption(
                      value: false,
                      label: 'By Category',
                      accentColor: Theme.of(context).colorScheme.primary,
                      softColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.14),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (!_isOverall) ...[
                if (categories.isEmpty)
                  Text(
                    'No expense categories available.',
                    style: TextStyle(color: colors.mutedText),
                  )
                else
                  DropdownButtonFormField<int>(
                    initialValue: categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : categories.first.id,
                    decoration: const InputDecoration(
                      labelText: 'Expense Category',
                      border: OutlineInputBorder(),
                    ),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Row(
                              children: [
                                Icon(
                                  appIconFromCode(c.iconCodePoint),
                                  size: 18,
                                  color: Color(c.colorValue),
                                ),
                                const SizedBox(width: 10),
                                Text(c.name),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: isEdit
                        ? null
                        : (v) => setState(() => _categoryId = v),
                  ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _amountCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Monthly Limit',
                  prefixText: '${currency.symbol} ',
                  hintText: currency.decimalDigits == 0 ? '1000000' : '500.00',
                  border: const OutlineInputBorder(),
                ),
                validator: (v) {
                  final parsed = CurrencyFormatter.parseToMinor(
                    v ?? '',
                    currency,
                  );
                  if (parsed <= 0) {
                    return 'Enter a valid amount greater than 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (!_isOverall && categories.isEmpty) ? null : _save,
                  child: Text(isEdit ? 'Save Changes' : 'Save Budget'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final currency = ref.read(settingsProvider).currency;
    final amountMinor =
        CurrencyFormatter.parseToMinor(_amountCtrl.text, currency);
    final db = ref.read(databaseProvider);

    await db.budgetDao.upsertBudget(
      categoryId: _isOverall ? null : _categoryId,
      amountMinor: amountMinor,
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    await ref.read(databaseProvider).budgetDao.deleteBudget(existing.id);
    if (mounted) Navigator.of(context).pop();
  }
}
