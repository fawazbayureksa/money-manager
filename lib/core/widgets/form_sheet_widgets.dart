import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';
import '../../data/database/daos/wallet_dao.dart';
import '../constants/app_constants.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';

/// Pure helpers for keypad-driven amount text editing and formatting.
class FormAmountHelper {
  const FormAmountHelper._();

  static String format(String amountText, CurrencyPreset currency) {
    if (amountText.endsWith('.')) {
      final base = amountText.substring(0, amountText.length - 1);
      final minor = CurrencyFormatter.parseToMinor(base, currency);
      final formatted = CurrencyFormatter.format(minor, currency);
      return '$formatted.';
    }
    final minor = CurrencyFormatter.parseToMinor(amountText, currency);
    if (minor == 0 && amountText == '0') {
      return CurrencyFormatter.format(0, currency);
    }
    return CurrencyFormatter.format(minor, currency);
  }

  static String appendKey(String amountText, String key) {
    if (key == '.') {
      if (amountText.contains('.')) return amountText;
      return '$amountText.';
    }
    if (key == '000') {
      if (amountText == '0') return amountText;
      if (amountText.length + 3 <= 12) return '$amountText$key';
      return amountText;
    }
    if (amountText == '0') return key;
    if (amountText.contains('.')) {
      final decPart = amountText.split('.').last;
      if (decPart.length >= 2) return amountText;
    }
    if (amountText.length < 12) return '$amountText$key';
    return amountText;
  }

  static String backspace(String amountText) {
    if (amountText.length <= 1) return '0';
    return amountText.substring(0, amountText.length - 1);
  }
}

class FormSheetHeader extends StatelessWidget {
  const FormSheetHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.backTooltip = 'Back',
    this.trailingIcon,
    this.trailingTooltip,
    this.trailingColor,
    this.onTrailingTap,
  });

  final String title;
  final VoidCallback onBack;
  final String backTooltip;
  final IconData? trailingIcon;
  final String? trailingTooltip;
  final Color? trailingColor;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          FormSheetCircleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: backTooltip,
            onTap: onBack,
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (trailingIcon != null && onTrailingTap != null)
            FormSheetCircleButton(
              icon: trailingIcon!,
              tooltip: trailingTooltip ?? 'Delete',
              iconColor: trailingColor,
              onTap: onTrailingTap!,
            )
          else
            const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class FormSheetCircleButton extends StatelessWidget {
  const FormSheetCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final button = Material(
      color: colors.surfaceCard,
      shape: CircleBorder(side: BorderSide(color: colors.cardBorder)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
    if (tooltip == null || tooltip!.isEmpty) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class FormAmountCard extends StatelessWidget {
  const FormAmountCard({
    super.key,
    this.label = 'Amount',
    required this.formattedAmount,
    required this.hasValue,
    required this.isKeypadOpen,
    required this.accentColor,
    required this.onTap,
    required this.onClear,
    this.clearTooltip = 'Clear amount',
  });

  final String label;
  final String formattedAmount;
  final bool hasValue;
  final bool isKeypadOpen;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final String clearTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isKeypadOpen ? accentColor : colors.cardBorder,
              width: isKeypadOpen ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formattedAmount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ],
                ),
              ),
              if (hasValue)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: clearTooltip,
                  icon: Icon(
                    Icons.cancel_rounded,
                    color: colors.mutedText,
                    size: 20,
                  ),
                  onPressed: onClear,
                )
              else
                Icon(
                  Icons.dialpad_rounded,
                  color: isKeypadOpen ? accentColor : colors.mutedText,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class FormNumericKeypad extends StatelessWidget {
  const FormNumericKeypad({
    super.key,
    required this.allowDecimal,
    required this.onKey,
    required this.onBackspace,
    required this.onClear,
  });

  final bool allowDecimal;
  final ValueChanged<String> onKey;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      [allowDecimal ? '.' : '000', '0', 'BACK'],
    ];

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        children: rows.map((row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: row.map((key) {
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: colors.canvas,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (key == 'BACK') {
                            onBackspace();
                          } else {
                            onKey(key);
                          }
                        },
                        onLongPress: key == 'BACK' ? onClear : null,
                        child: SizedBox(
                          height: 42,
                          child: Center(
                            child: key == 'BACK'
                                ? const Icon(Icons.backspace_outlined, size: 19)
                                : Text(
                                    key,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class FormQuickTile extends StatelessWidget {
  const FormQuickTile({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
    this.unselectedIconColor,
    this.maxLines = 2,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final Color? unselectedIconColor;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final iconColor = selected ? color : (unselectedIconColor ?? color);
    return Material(
      color: selected ? color.withValues(alpha: 0.10) : colors.canvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : colors.cardBorder,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: iconColor.withValues(alpha: 0.15),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? color : null,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FormCategorySectionCard extends StatelessWidget {
  const FormCategorySectionCard({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.accentColor,
    required this.onSelect,
    required this.onSeeAll,
  });

  final List<Category> categories;
  final int? selectedCategoryId;
  final Color accentColor;
  final ValueChanged<int> onSelect;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hasMore = categories.length > 4;
    final quickCats = hasMore ? categories.take(4).toList() : categories;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Category',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              InkWell(
                onTap: onSeeAll,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'See all',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: accentColor,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: accentColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (categories.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No categories available',
                style: TextStyle(color: colors.mutedText),
              ),
            )
          else
            Row(
              children: [
                for (var i = 0; i < quickCats.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: FormQuickTile(
                      label: quickCats[i].name,
                      icon: appIconFromCode(quickCats[i].iconCodePoint),
                      color: Color(quickCats[i].colorValue),
                      selected: quickCats[i].id == selectedCategoryId,
                      onTap: () => onSelect(quickCats[i].id),
                    ),
                  ),
                ],
                if (hasMore) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FormQuickTile(
                      label: 'More',
                      icon: Icons.more_horiz_rounded,
                      color: colors.mutedText,
                      selected: !quickCats.any((c) => c.id == selectedCategoryId),
                      onTap: onSeeAll,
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

class FormSelectorRowCard extends StatelessWidget {
  const FormSelectorRowCard({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.iconBg,
    this.leadingDotColor,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final Color? iconBg;
  final Color? leadingDotColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg ?? colors.canvas,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: iconColor ?? colors.mutedText,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.mutedText,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (icon == null && leadingDotColor != null) ...[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: leadingDotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FormTextFieldCard extends StatelessWidget {
  const FormTextFieldCard({
    super.key,
    required this.controller,
    required this.label,
    required this.hintText,
    this.leadingIcon,
    this.leadingIconColor,
    this.leadingIconBg,
    this.textCapitalization = TextCapitalization.sentences,
    this.validator,
    this.onTap,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Color? leadingIconBg;
  final TextCapitalization textCapitalization;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fieldColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.mutedText,
              ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          textCapitalization: textCapitalization,
          onTap: onTap,
          validator: validator,
          decoration: InputDecoration(
            hintText: hintText,
            filled: true,
            fillColor: colors.canvas,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.cardBorder),
      ),
      child: leadingIcon == null
          ? fieldColumn
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: leadingIconBg ?? colors.canvas,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    leadingIcon,
                    size: 19,
                    color: leadingIconColor ?? colors.mutedText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: fieldColumn),
              ],
            ),
    );
  }
}

class FormPrimaryButton extends StatelessWidget {
  const FormPrimaryButton({
    super.key,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fgColor = color.computeLuminance() > 0.179
        ? const Color(0xFF0F141E)
        : Colors.white;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: fgColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

Future<int?> showCategoryPickerSheet(
  BuildContext context, {
  required List<Category> categories,
  required int? selectedCategoryId,
}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final colors = ctx.appColors;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Category',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.85,
                  ),
                  itemBuilder: (_, index) {
                    final cat = categories[index];
                    final catColor = Color(cat.colorValue);
                    final isSelected = cat.id == selectedCategoryId;
                    return InkWell(
                      onTap: () => Navigator.pop(ctx, cat.id),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? catColor.withValues(alpha: 0.12)
                              : colors.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? catColor : colors.cardBorder,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                                  catColor.withValues(alpha: 0.14),
                              child: Icon(
                                appIconFromCode(cat.iconCodePoint),
                                size: 18,
                                color: catColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              cat.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<int?> showWalletPickerSheet(
  BuildContext context, {
  required List<WalletWithBalance> wallets,
  required int? selectedWalletId,
  required CurrencyPreset currency,
  String title = 'Select Wallet',
}) {
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final colors = ctx.appColors;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: wallets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final item = wallets[index];
                    final w = item.wallet;
                    final wColor = Color(w.colorValue);
                    final isSelected = w.id == selectedWalletId;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: isSelected ? wColor : colors.cardBorder,
                        ),
                      ),
                      tileColor: isSelected
                          ? wColor.withValues(alpha: 0.08)
                          : colors.surfaceCard,
                      leading: CircleAvatar(
                        backgroundColor: wColor.withValues(alpha: 0.14),
                        child: Icon(
                          appIconFromCode(w.iconCodePoint),
                          color: wColor,
                        ),
                      ),
                      title: Text(
                        w.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        CurrencyFormatter.format(item.balanceMinor, currency),
                        style: TextStyle(color: colors.mutedText),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_circle_rounded, color: wColor)
                          : null,
                      onTap: () => Navigator.pop(ctx, w.id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
