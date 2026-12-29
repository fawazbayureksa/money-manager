import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/form_sheet_widgets.dart';
import '../../data/database/app_database.dart';

class WalletFormSheet extends ConsumerStatefulWidget {
  const WalletFormSheet({super.key, this.existing});

  final Wallet? existing;

  @override
  ConsumerState<WalletFormSheet> createState() => _WalletFormSheetState();
}

class _WalletFormSheetState extends ConsumerState<WalletFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late String _amountText;
  late String _targetAmountText;
  DateTime? _targetDate;
  late String _walletType;
  late int _iconCodePoint;
  late int _colorValue;
  bool _showKeypad = false;
  bool _showTargetKeypad = false;
  String? _goalErrorText;

  static const _walletTypes = [
    ('cash', 'Cash', Icons.account_balance_wallet_rounded),
    ('bank', 'Bank', Icons.account_balance_rounded),
    ('ewallet', 'E-Wallet', Icons.smartphone_rounded),
    ('savings', 'Savings', Icons.savings_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final w = widget.existing;
    final currency = ref.read(settingsProvider).currency;
    _nameCtrl = TextEditingController(text: w?.name ?? '');
    if (w != null) {
      final raw = CurrencyFormatter.minorToInputString(
        w.initialBalanceMinor,
        currency,
      );
      _amountText = raw.isEmpty ? '0' : raw;
      if ((w.targetAmountMinor ?? 0) > 0) {
        final targetRaw = CurrencyFormatter.minorToInputString(
          w.targetAmountMinor!,
          currency,
        );
        _targetAmountText = targetRaw.isEmpty ? '0' : targetRaw;
      } else {
        _targetAmountText = '0';
      }
      _targetDate = w.targetDate;
    } else {
      _amountText = '0';
      _targetAmountText = '0';
      _targetDate = null;
    }
    _walletType = w?.walletType ?? 'cash';
    _iconCodePoint =
        w?.iconCodePoint ?? Icons.account_balance_wallet_rounded.codePoint;
    _colorValue = w?.colorValue ?? kSwatchColors.first.toARGB32();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(settingsProvider).currency;
    final flags = ref.watch(featureFlagsProvider);
    final isEdit = widget.existing != null;
    final accentColor = Color(_colorValue);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FormSheetHeader(
              title: isEdit ? 'Edit Wallet' : 'Add Wallet',
              onBack: () => Navigator.pop(context),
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
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Wallet Name Card with live icon & color preview
                      FormTextFieldCard(
                        controller: _nameCtrl,
                        label: 'Wallet Name',
                        hintText: 'e.g., Main Bank, Cash, GoPay',
                        textCapitalization: TextCapitalization.words,
                        leadingIcon: appIconFromCode(_iconCodePoint),
                        leadingIconColor: accentColor,
                        leadingIconBg: accentColor.withValues(alpha: 0.14),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a name'
                            : null,
                        onTap: () {
                          if (_showKeypad || _showTargetKeypad) {
                            setState(() {
                              _showKeypad = false;
                              _showTargetKeypad = false;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),

                      // Initial Balance Card + Collapsible Numeric Keypad
                      FormAmountCard(
                        label: 'Initial Balance',
                        formattedAmount:
                            FormAmountHelper.format(_amountText, currency),
                        hasValue: _amountText != '0',
                        isKeypadOpen: _showKeypad,
                        accentColor: accentColor,
                        clearTooltip: 'Clear balance',
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _showKeypad = !_showKeypad;
                            if (_showKeypad) _showTargetKeypad = false;
                          });
                        },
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

                      // Wallet Type Selector Card
                      _WalletTypeSectionCard(
                        types: _walletTypes,
                        selectedType: _walletType,
                        accentColor: accentColor,
                        onSelect: (type) => setState(() {
                          _walletType = type;
                          if (type != 'savings') {
                            _showTargetKeypad = false;
                            _goalErrorText = null;
                          }
                        }),
                      ),
                      const SizedBox(height: 12),

                      // Optional Savings Goal Section (only for 'savings' wallets in Full Mode)
                      if (flags.enableSavingsGoals &&
                          _walletType == 'savings') ...[
                        _SavingsGoalFormSection(
                          targetAmountText: _targetAmountText,
                          targetDate: _targetDate,
                          currency: currency,
                          accentColor: accentColor,
                          isKeypadOpen: _showTargetKeypad,
                          errorText: _goalErrorText,
                          onToggleKeypad: () {
                            FocusScope.of(context).unfocus();
                            setState(() {
                              _showTargetKeypad = !_showTargetKeypad;
                              if (_showTargetKeypad) _showKeypad = false;
                            });
                          },
                          onKey: (key) => setState(() {
                            _targetAmountText = FormAmountHelper.appendKey(
                              _targetAmountText,
                              key,
                            );
                            _goalErrorText = null;
                          }),
                          onBackspace: () => setState(() {
                            _targetAmountText = FormAmountHelper.backspace(
                              _targetAmountText,
                            );
                            _goalErrorText = null;
                          }),
                          onClearAmount: () => setState(() {
                            _targetAmountText = '0';
                            _goalErrorText = null;
                          }),
                          onPickDate: _pickTargetDate,
                          onClearDate: () => setState(() {
                            _targetDate = null;
                            _goalErrorText = null;
                          }),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Color Selector Card
                      _ColorSectionCard(
                        selectedColorValue: _colorValue,
                        onSelect: (val) => setState(() => _colorValue = val),
                      ),
                      const SizedBox(height: 12),

                      // Icon Selector Card
                      _IconSectionCard(
                        selectedIconCodePoint: _iconCodePoint,
                        accentColor: accentColor,
                        onSelect: (codePoint) =>
                            setState(() => _iconCodePoint = codePoint),
                      ),
                      const SizedBox(height: 16),

                      // Primary Save Button
                      FormPrimaryButton(
                        label: isEdit ? 'Update Wallet' : 'Save Wallet',
                        color: accentColor,
                        onPressed: _save,
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTargetDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final initial = _targetDate ?? DateTime(now.year, now.month + 1, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _targetDate = DateTime(picked.year, picked.month, picked.day);
      _goalErrorText = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final currency = ref.read(settingsProvider).currency;
    final initialMinor =
        CurrencyFormatter.parseToMinor(_amountText, currency);

    final enableSavingsGoals = ref.read(featureFlagsProvider).enableSavingsGoals;
    int? targetMinor;
    DateTime? targetDate;
    if (_walletType == 'savings') {
      if (enableSavingsGoals) {
        final hasAmountInput = _targetAmountText != '0';
        final parsedTarget = hasAmountInput
            ? CurrencyFormatter.parseToMinor(_targetAmountText, currency)
            : 0;
        if ((hasAmountInput && parsedTarget <= 0) ||
            (_targetDate != null && parsedTarget <= 0)) {
          setState(() {
            _goalErrorText = 'Enter a target amount greater than 0';
          });
          return;
        }
        if (parsedTarget > 0) {
          targetMinor = parsedTarget;
          targetDate = _targetDate;
        }
      } else if (widget.existing != null) {
        targetMinor = widget.existing!.targetAmountMinor;
        targetDate = widget.existing!.targetDate;
      }
    }

    final dao = ref.read(databaseProvider).walletDao;

    if (widget.existing == null) {
      await dao.createWallet(
        WalletsCompanion.insert(
          name: _nameCtrl.text.trim(),
          walletType: Value(_walletType),
          initialBalanceMinor: Value(initialMinor),
          iconCodePoint: _iconCodePoint,
          colorValue: _colorValue,
          targetAmountMinor: Value(targetMinor),
          targetDate: Value(targetDate),
        ),
      );
    } else {
      final w = widget.existing!;
      await dao.updateWallet(
        WalletsCompanion(
          id: Value(w.id),
          name: Value(_nameCtrl.text.trim()),
          walletType: Value(_walletType),
          initialBalanceMinor: Value(initialMinor),
          iconCodePoint: Value(_iconCodePoint),
          colorValue: Value(_colorValue),
          isArchived: Value(w.isArchived),
          sortOrder: Value(w.sortOrder),
          targetAmountMinor: Value(targetMinor),
          targetDate: Value(targetDate),
          createdAt: Value(w.createdAt),
        ),
      );
    }

    if (mounted) Navigator.pop(context);
  }
}

class _WalletTypeSectionCard extends StatelessWidget {
  const _WalletTypeSectionCard({
    required this.types,
    required this.selectedType,
    required this.accentColor,
    required this.onSelect,
  });

  final List<(String, String, IconData)> types;
  final String selectedType;
  final Color accentColor;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Wallet Type',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < types.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: FormQuickTile(
                    label: types[i].$2,
                    icon: types[i].$3,
                    color: accentColor,
                    unselectedIconColor: colors.mutedText,
                    maxLines: 1,
                    selected: types[i].$1 == selectedType,
                    onTap: () => onSelect(types[i].$1),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ColorSectionCard extends StatelessWidget {
  const _ColorSectionCard({
    required this.selectedColorValue,
    required this.onSelect,
  });

  final int selectedColorValue;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Color',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: kSwatchColors.map((c) {
              final val = c.toARGB32();
              final selected = selectedColorValue == val;
              return GestureDetector(
                onTap: () => onSelect(val),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: selected
                        ? Border.all(
                            color: colors.surfaceCard,
                            width: 2.5,
                          )
                        : null,
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: c.withValues(alpha: 0.45),
                              blurRadius: 0,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _IconSectionCard extends StatelessWidget {
  const _IconSectionCard({
    required this.selectedIconCodePoint,
    required this.accentColor,
    required this.onSelect,
  });

  final int selectedIconCodePoint;
  final Color accentColor;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Icon',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kAppIcons.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final icon = kAppIcons[index];
                final selected = icon.codePoint == selectedIconCodePoint;
                return Material(
                  color: selected
                      ? accentColor.withValues(alpha: 0.12)
                      : colors.canvas,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () => onSelect(icon.codePoint),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? accentColor : colors.cardBorder,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: selected ? accentColor : colors.mutedText,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SavingsGoalFormSection extends StatelessWidget {
  const _SavingsGoalFormSection({
    required this.targetAmountText,
    required this.targetDate,
    required this.currency,
    required this.accentColor,
    required this.isKeypadOpen,
    required this.errorText,
    required this.onToggleKeypad,
    required this.onKey,
    required this.onBackspace,
    required this.onClearAmount,
    required this.onPickDate,
    required this.onClearDate,
  });

  final String targetAmountText;
  final DateTime? targetDate;
  final CurrencyPreset currency;
  final Color accentColor;
  final bool isKeypadOpen;
  final String? errorText;
  final VoidCallback onToggleKeypad;
  final ValueChanged<String> onKey;
  final VoidCallback onBackspace;
  final VoidCallback onClearAmount;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasAmount = targetAmountText != '0';
    final displayAmount = (!hasAmount && !isKeypadOpen)
        ? 'Not set'
        : FormAmountHelper.format(targetAmountText, currency);
    final errorFg = isDark ? colors.expense : const Color(0xFFBE123C);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Savings Goal (Optional)',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 10),
          FormAmountCard(
            label: 'Target Amount',
            formattedAmount: displayAmount,
            hasValue: hasAmount,
            isKeypadOpen: isKeypadOpen,
            accentColor: accentColor,
            clearTooltip: 'Clear target amount',
            onTap: onToggleKeypad,
            onClear: onClearAmount,
          ),
          if (errorText != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 16, color: errorFg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: errorFg,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ],
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: isKeypadOpen
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: FormNumericKeypad(
                allowDecimal: currency.decimalDigits > 0,
                onKey: onKey,
                onBackspace: onBackspace,
                onClear: onClearAmount,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: colors.canvas,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.cardBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.event_outlined,
                        size: 18,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Target Date (Optional)',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            targetDate != null
                                ? DateFormat('MMM d, yyyy').format(targetDate!)
                                : 'No deadline',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    if (targetDate != null)
                      IconButton(
                        tooltip: 'Clear target date',
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 19,
                          color: colors.mutedText,
                        ),
                        onPressed: onClearDate,
                      )
                    else
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colors.mutedText,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
