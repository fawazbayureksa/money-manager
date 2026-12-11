import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  late String _walletType;
  late int _iconCodePoint;
  late int _colorValue;
  bool _showKeypad = false;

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
    } else {
      _amountText = '0';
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
                          if (_showKeypad) setState(() => _showKeypad = false);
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
                          setState(() => _showKeypad = !_showKeypad);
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
                        onSelect: (type) => setState(() => _walletType = type),
                      ),
                      const SizedBox(height: 12),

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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final currency = ref.read(settingsProvider).currency;
    final initialMinor =
        CurrencyFormatter.parseToMinor(_amountText, currency);
    final dao = ref.read(databaseProvider).walletDao;

    if (widget.existing == null) {
      await dao.createWallet(
        WalletsCompanion.insert(
          name: _nameCtrl.text.trim(),
          walletType: Value(_walletType),
          initialBalanceMinor: Value(initialMinor),
          iconCodePoint: _iconCodePoint,
          colorValue: _colorValue,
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
