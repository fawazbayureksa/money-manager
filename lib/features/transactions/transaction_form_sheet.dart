import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/app_segmented_tabs.dart';
import '../../core/widgets/form_sheet_widgets.dart';
import '../../data/database/app_database.dart';
import '../../data/database/daos/transaction_dao.dart';
import '../../data/database/daos/wallet_dao.dart';

class TransactionFormSheet extends ConsumerStatefulWidget {
  const TransactionFormSheet({
    super.key,
    this.existing,
    this.initialTxType,
    this.initialDestinationWalletId,
  });

  final TransactionDetail? existing;
  final String? initialTxType;
  final int? initialDestinationWalletId;

  @override
  ConsumerState<TransactionFormSheet> createState() =>
      _TransactionFormSheetState();
}

class _TransactionFormSheetState extends ConsumerState<TransactionFormSheet> {
  late String _txType; // expense | income | transfer
  late String _amountText;
  late DateTime _date;
  late final TextEditingController _noteCtrl;

  int? _walletId;
  int? _destWalletId;
  int? _categoryId;
  bool _showKeypad = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final currency = ref.read(settingsProvider).currency;
    if (ex != null) {
      _txType = ex.transaction.txType;
      _amountText = CurrencyFormatter.minorToInputString(
        ex.transaction.amountMinor,
        currency,
      );
      if (_amountText.isEmpty) _amountText = '0';
      _date = ex.transaction.transactionDate;
      _noteCtrl = TextEditingController(text: ex.transaction.note);
      _walletId = ex.transaction.walletId;
      _destWalletId = ex.transaction.destinationWalletId;
      _categoryId = ex.transaction.categoryId;
    } else {
      _txType = widget.initialTxType ?? 'expense';
      _amountText = '0';
      _date = DateTime.now();
      _noteCtrl = TextEditingController();
      if (_txType == 'transfer') {
        _destWalletId = widget.initialDestinationWalletId;
      }
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final currency = ref.watch(settingsProvider).currency;
    final wallets = ref.watch(walletsProvider).valueOrNull ?? [];
    final categories = ref
            .watch(
              _txType == 'income'
                  ? incomeCategoriesProvider
                  : expenseCategoriesProvider,
            )
            .valueOrNull ??
        [];

    // Ensure valid defaults once streams emit
    if (_walletId == null && wallets.isNotEmpty) {
      if (_txType == 'transfer' && _destWalletId != null) {
        _walletId = wallets
            .firstWhere(
              (w) => w.wallet.id != _destWalletId,
              orElse: () => wallets.first,
            )
            .wallet
            .id;
      } else {
        _walletId = wallets.first.wallet.id;
      }
    }
    if (_txType == 'transfer' &&
        _destWalletId == null &&
        wallets.length >= 2) {
      _destWalletId = wallets
          .firstWhere(
            (w) => w.wallet.id != _walletId,
            orElse: () => wallets.last,
          )
          .wallet
          .id;
    }
    if (_txType != 'transfer' &&
        (_categoryId == null ||
            !categories.any((c) => c.id == _categoryId)) &&
        categories.isNotEmpty) {
      _categoryId = categories.first.id;
    }

    final isEdit = widget.existing != null;
    final typeColor = switch (_txType) {
      'income' => colors.income,
      'transfer' => colors.transfer,
      _ => colors.expense,
    };
    final typeSoftColor = switch (_txType) {
      'income' => colors.incomeSoft,
      'transfer' => colors.transferSoft,
      _ => colors.expenseSoft,
    };

    final selectedWallet = wallets
        .where((w) => w.wallet.id == _walletId)
        .cast<WalletWithBalance?>()
        .firstOrNull;
    final selectedDestWallet = wallets
        .where((w) => w.wallet.id == _destWalletId)
        .cast<WalletWithBalance?>()
        .firstOrNull;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FormSheetHeader(
              title: isEdit ? 'Edit Transaction' : 'Add Transaction',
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
                    // Segmented Type Tabs
                    AppSegmentedTabs<String>(
                      height: 48,
                      borderRadius: 99,
                      selectedValue: _txType,
                      onChanged: (v) {
                        setState(() {
                          _txType = v;
                          _categoryId = null;
                        });
                      },
                      options: [
                        AppTabOption(
                          value: 'expense',
                          label: 'Expense',
                          icon: Icons.arrow_upward_rounded,
                          accentColor: colors.expense,
                          softColor: colors.expenseSoft,
                        ),
                        AppTabOption(
                          value: 'income',
                          label: 'Income',
                          icon: Icons.arrow_downward_rounded,
                          accentColor: colors.income,
                          softColor: colors.incomeSoft,
                        ),
                        AppTabOption(
                          value: 'transfer',
                          label: 'Transfer',
                          icon: Icons.swap_horiz_rounded,
                          accentColor: colors.transfer,
                          softColor: colors.transferSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Amount Card + Collapsible Numeric Keypad
                    FormAmountCard(
                      formattedAmount:
                          FormAmountHelper.format(_amountText, currency),
                      hasValue: _amountText != '0',
                      isKeypadOpen: _showKeypad,
                      accentColor: typeColor,
                      onTap: () => setState(() => _showKeypad = !_showKeypad),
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

                    // Category Quick Grid Card (Expense / Income)
                    if (_txType != 'transfer') ...[
                      FormCategorySectionCard(
                        categories: categories,
                        selectedCategoryId: _categoryId,
                        accentColor: typeColor,
                        onSelect: (id) => setState(() => _categoryId = id),
                        onSeeAll: () => _openCategoryPicker(categories),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Date Row Card
                    FormSelectorRowCard(
                      icon: Icons.calendar_month_rounded,
                      iconColor: typeColor,
                      iconBg: typeSoftColor,
                      label: 'Date',
                      value: DateFormat('MMM d, yyyy • HH:mm').format(_date),
                      onTap: _pickDate,
                    ),
                    const SizedBox(height: 12),

                    // Wallet / Payment Method Row Card
                    FormSelectorRowCard(
                      icon: selectedWallet != null
                          ? appIconFromCode(selectedWallet.wallet.iconCodePoint)
                          : Icons.account_balance_wallet_rounded,
                      iconColor: selectedWallet != null
                          ? Color(selectedWallet.wallet.colorValue)
                          : colors.income,
                      iconBg: (selectedWallet != null
                              ? Color(selectedWallet.wallet.colorValue)
                              : colors.income)
                          .withValues(alpha: 0.14),
                      label: _txType == 'transfer'
                          ? 'From Wallet'
                          : 'Payment Method',
                      value: selectedWallet?.wallet.name ?? 'Select wallet',
                      onTap: () => _openWalletPicker(
                        wallets: wallets,
                        selectedId: _walletId,
                        title: _txType == 'transfer'
                            ? 'From Wallet'
                            : 'Payment Method',
                        onSelected: (id) => setState(() => _walletId = id),
                      ),
                    ),

                    if (_txType == 'transfer') ...[
                      const SizedBox(height: 12),
                      FormSelectorRowCard(
                        icon: selectedDestWallet != null
                            ? appIconFromCode(
                                selectedDestWallet.wallet.iconCodePoint,
                              )
                            : Icons.account_balance_wallet_outlined,
                        iconColor: selectedDestWallet != null
                            ? Color(selectedDestWallet.wallet.colorValue)
                            : colors.transfer,
                        iconBg: (selectedDestWallet != null
                                ? Color(selectedDestWallet.wallet.colorValue)
                                : colors.transfer)
                            .withValues(alpha: 0.14),
                        label: 'To Wallet',
                        value:
                            selectedDestWallet?.wallet.name ?? 'Select wallet',
                        onTap: () => _openWalletPicker(
                          wallets: wallets,
                          selectedId: _destWalletId,
                          title: 'To Wallet',
                          onSelected: (id) =>
                              setState(() => _destWalletId = id),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Notes Card
                    FormTextFieldCard(
                      controller: _noteCtrl,
                      label: 'Notes (Optional)',
                      hintText: 'Lunch with team',
                      leadingIcon: Icons.notes_rounded,
                    ),
                    const SizedBox(height: 16),

                    // Primary Save Button
                    FormPrimaryButton(
                      label: isEdit ? 'Update Transaction' : 'Save Transaction',
                      color: typeColor,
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
    required String title,
    required ValueChanged<int> onSelected,
  }) async {
    final picked = await showWalletPickerSheet(
      context,
      wallets: wallets,
      selectedWalletId: selectedId,
      currency: ref.read(settingsProvider).currency,
      title: title,
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    setState(() {
      _date = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _date.hour,
        pickedTime?.minute ?? _date.minute,
      );
    });
  }

  Future<void> _save() async {
    final currency = ref.read(settingsProvider).currency;
    final amountMinor = CurrencyFormatter.parseToMinor(_amountText, currency);
    if (amountMinor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an amount greater than 0')),
      );
      return;
    }
    if (_walletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create a wallet first')),
      );
      return;
    }
    if (_txType == 'transfer') {
      if (_destWalletId == null || _destWalletId == _walletId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select a different destination wallet for transfer'),
          ),
        );
        return;
      }
    }

    final dao = ref.read(databaseProvider).transactionDao;
    final note = _noteCtrl.text.trim();

    if (widget.existing == null) {
      await dao.createTransaction(
        TransactionsCompanion.insert(
          txType: _txType,
          amountMinor: amountMinor,
          walletId: _walletId!,
          destinationWalletId: Value(
            _txType == 'transfer' ? _destWalletId : null,
          ),
          categoryId: Value(_txType == 'transfer' ? null : _categoryId),
          note: Value(note),
          transactionDate: _date,
        ),
      );
    } else {
      final t = widget.existing!.transaction;
      await dao.updateTransaction(
        TransactionsCompanion(
          id: Value(t.id),
          txType: Value(_txType),
          amountMinor: Value(amountMinor),
          walletId: Value(_walletId!),
          destinationWalletId: Value(
            _txType == 'transfer' ? _destWalletId : null,
          ),
          categoryId: Value(_txType == 'transfer' ? null : _categoryId),
          recurringBillId: Value(t.recurringBillId),
          note: Value(note),
          transactionDate: Value(_date),
          createdAt: Value(t.createdAt),
        ),
      );
    }

    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final t = widget.existing!.transaction;
    await ref.read(databaseProvider).transactionDao.deleteTransaction(t.id);
    if (mounted) Navigator.pop(context);
  }
}
