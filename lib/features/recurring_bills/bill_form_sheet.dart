import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/app_segmented_tabs.dart';
import '../../core/widgets/form_sheet_widgets.dart';
import '../../data/database/app_database.dart';
import '../../data/database/daos/wallet_dao.dart';

class BillFormSheet extends ConsumerStatefulWidget {
  const BillFormSheet({super.key, this.existing});

  final RecurringBill? existing;

  @override
  ConsumerState<BillFormSheet> createState() => _BillFormSheetState();
}

class _BillFormSheetState extends ConsumerState<BillFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _noteCtrl;

  late String _amountText;
  late BillFrequency _frequency;
  late DateTime _nextDueDate;
  int? _walletId;
  int? _categoryId;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    final currency = ref.read(settingsProvider).currency;
    _titleCtrl = TextEditingController(text: b?.title ?? '');
    if (b != null) {
      _amountText = CurrencyFormatter.minorToInputString(
        b.amountMinor,
        currency,
      );
      if (_amountText.isEmpty) _amountText = '0';
    } else {
      _amountText = '0';
    }
    _noteCtrl = TextEditingController(text: b?.note ?? '');
    _frequency = b != null
        ? BillFrequency.values.firstWhere(
            (e) => e.name == b.frequency,
            orElse: () => BillFrequency.monthly,
          )
        : BillFrequency.monthly;
    _nextDueDate = b?.nextDueDate ?? AppDateUtils.dateOnly(DateTime.now());
    _walletId = b?.walletId;
    _categoryId = b?.categoryId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final currency = ref.watch(settingsProvider).currency;
    final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull ?? [];

    if (_walletId == null && wallets.isNotEmpty) {
      _walletId = wallets.first.wallet.id;
    }
    if ((_categoryId == null ||
            !categories.any((c) => c.id == _categoryId)) &&
        categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    final isEdit = widget.existing != null;
    final accentColor = colors.expense;
    final accentSoftColor = colors.expenseSoft;

    final selectedWallet = wallets
        .where((w) => w.wallet.id == _walletId)
        .cast<WalletWithBalance?>()
        .firstOrNull;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FormSheetHeader(
                title: isEdit ? 'Edit Bill' : 'New Recurring Bill',
                onBack: () => Navigator.pop(context),
                trailingIcon: isEdit ? Icons.delete_outline_rounded : null,
                trailingColor: colors.expense,
                onTrailingTap: isEdit ? _delete : null,
              ),

              // Scrollable Form Body
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    MediaQuery.of(context).viewInsets.bottom + 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Frequency Segmented Tabs (text-only to avoid icon clutter)
                      AppSegmentedTabs<BillFrequency>(
                        height: 46,
                        borderRadius: 99,
                        selectedValue: _frequency,
                        onChanged: (v) => setState(() => _frequency = v),
                        options: BillFrequency.values.map((f) {
                          return AppTabOption(
                            value: f,
                            label: f.name[0].toUpperCase() + f.name.substring(1),
                            accentColor: accentColor,
                            softColor: accentSoftColor,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      // Amount Card + Collapsible Numeric Keypad
                      FormAmountCard(
                        formattedAmount:
                            FormAmountHelper.format(_amountText, currency),
                        hasValue: _amountText != '0',
                        isKeypadOpen: _showKeypad,
                        accentColor: accentColor,
                        onTap: () =>
                            setState(() => _showKeypad = !_showKeypad),
                        onClear: () => setState(() => _amountText = '0'),
                      ),
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 220),
                        crossFadeState: _showKeypad
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        firstChild: const SizedBox.shrink(),
                        secondChild: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: FormNumericKeypad(
                            allowDecimal: currency.decimalDigits > 0,
                            onKey: (key) => setState(
                              () => _amountText =
                                  FormAmountHelper.appendKey(_amountText, key),
                            ),
                            onBackspace: () => setState(
                              () => _amountText =
                                  FormAmountHelper.backspace(_amountText),
                            ),
                            onClear: () => setState(() => _amountText = '0'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Bill Title Card
                      FormTextFieldCard(
                        controller: _titleCtrl,
                        label: 'Bill Title',
                        hintText: 'e.g., Internet, Rent, Spotify',
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a title'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      // Category Quick Grid Card
                      FormCategorySectionCard(
                        categories: categories,
                        selectedCategoryId: _categoryId,
                        accentColor: accentColor,
                        onSelect: (id) => setState(() => _categoryId = id),
                        onSeeAll: () => _openCategoryPicker(categories),
                      ),
                      const SizedBox(height: 12),

                      // Next Due Date Row Card
                      FormSelectorRowCard(
                        label: 'Next Due Date',
                        value: DateFormat('EEE, d MMM yyyy')
                            .format(_nextDueDate),
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: 12),

                      // Pay From Wallet Row Card
                      FormSelectorRowCard(
                        label: 'Pay From Wallet',
                        value: selectedWallet?.wallet.name ?? 'Select wallet',
                        leadingDotColor: selectedWallet != null
                            ? Color(selectedWallet.wallet.colorValue)
                            : null,
                        onTap: () => _openWalletPicker(
                          wallets: wallets,
                          selectedId: _walletId,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Notes Card
                      FormTextFieldCard(
                        controller: _noteCtrl,
                        label: 'Notes (Optional)',
                        hintText: 'Account number, reminder, etc.',
                      ),
                      const SizedBox(height: 16),

                      // Primary Save Button
                      FormPrimaryButton(
                        label: isEdit ? 'Save Changes' : 'Create Bill',
                        color: accentColor,
                        onPressed: _save,
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCategoryPicker(List<Category> categories) async {
    final selected = await showCategoryPickerSheet(
      context,
      categories: categories,
      selectedCategoryId: _categoryId,
    );
    if (selected != null) {
      setState(() => _categoryId = selected);
    }
  }

  Future<void> _openWalletPicker({
    required List<WalletWithBalance> wallets,
    required int? selectedId,
  }) async {
    final picked = await showWalletPickerSheet(
      context,
      wallets: wallets,
      selectedWalletId: selectedId,
      currency: ref.read(settingsProvider).currency,
      title: 'Pay From Wallet',
    );
    if (picked != null) {
      setState(() => _walletId = picked);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _nextDueDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final currency = ref.read(settingsProvider).currency;
    final amountMinor = CurrencyFormatter.parseToMinor(_amountText, currency);
    if (amountMinor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an amount greater than 0')),
      );
      return;
    }
    if (_walletId == null || _categoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a wallet and category')),
      );
      return;
    }

    final dao = ref.read(databaseProvider).billDao;

    if (widget.existing == null) {
      await dao.createBill(
        RecurringBillsCompanion.insert(
          title: _titleCtrl.text.trim(),
          amountMinor: amountMinor,
          walletId: _walletId!,
          categoryId: _categoryId!,
          frequency: _frequency.name,
          nextDueDate: _nextDueDate,
          note: Value(_noteCtrl.text.trim()),
        ),
      );
    } else {
      final b = widget.existing!;
      await dao.updateBill(
        RecurringBillsCompanion(
          id: Value(b.id),
          title: Value(_titleCtrl.text.trim()),
          amountMinor: Value(amountMinor),
          walletId: Value(_walletId!),
          categoryId: Value(_categoryId!),
          frequency: Value(_frequency.name),
          nextDueDate: Value(_nextDueDate),
          isActive: Value(b.isActive),
          note: Value(_noteCtrl.text.trim()),
          createdAt: Value(b.createdAt),
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final b = widget.existing!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Recurring Bill'),
        content: Text('Delete "${b.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(databaseProvider).billDao.deleteBill(b.id);
      if (mounted) Navigator.pop(context);
    }
  }
}
