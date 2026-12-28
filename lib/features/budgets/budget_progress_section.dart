import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/database/daos/budget_dao.dart';
import 'budget_form_sheet.dart';

class BudgetProgressSection extends StatelessWidget {
  const BudgetProgressSection({
    super.key,
    required this.budgets,
    required this.currency,
    this.hideValues = false,
    this.title = 'Monthly Budgets',
  });

  final List<BudgetProgress> budgets;
  final CurrencyPreset currency;
  final bool hideValues;
  final String title;

  String _formatAmount(int minor) {
    if (hideValues) return '••••••';
    return CurrencyFormatter.format(minor, currency);
  }

  void _openForm(BuildContext context, {BudgetProgress? item}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BudgetFormSheet(existing: item?.budget),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _openForm(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'Set Budget',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (budgets.isEmpty)
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openForm(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.track_changes_rounded,
                        color: colors.mutedText,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Set a monthly limit overall or per category to track spending.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colors.mutedText),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colors.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < budgets.length; i++) ...[
                    _BudgetTile(
                      item: budgets[i],
                      formatAmount: _formatAmount,
                      onTap: () => _openForm(context, item: budgets[i]),
                    ),
                    if (i < budgets.length - 1)
                      Divider(height: 1, color: colors.cardBorder),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BudgetTile extends StatelessWidget {
  const _BudgetTile({
    required this.item,
    required this.formatAmount,
    required this.onTap,
  });

  final BudgetProgress item;
  final String Function(int minor) formatAmount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final category = item.category;
    final label = category?.name ?? 'Overall Monthly';
    final iconData = category != null
        ? appIconFromCode(category.iconCodePoint)
        : Icons.account_balance_wallet_outlined;
    final baseColor = category != null
        ? Color(category.colorValue)
        : Theme.of(context).colorScheme.primary;

    final statusColor = item.isExceeded
        ? colors.expense
        : (item.isWarning ? colors.warning : colors.income);

    final pctText = '${(item.ratio * 100).round()}%';
    final remainingLabel = item.remainingMinor >= 0
        ? '${formatAmount(item.remainingMinor)} left'
        : '${formatAmount(-item.remainingMinor)} over';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: baseColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(iconData, size: 17, color: baseColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                if (item.isExceeded || item.isWarning) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: item.isExceeded
                          ? colors.expenseSoft
                          : colors.warningSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      item.isExceeded ? 'Over $pctText' : 'Warning $pctText',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else ...[
                  Text(
                    pctText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.mutedText,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  remainingLabel,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: item.isExceeded
                            ? colors.expense
                            : colors.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: item.ratio.clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: colors.cardBorder.withValues(alpha: 0.5),
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${formatAmount(item.spentMinor)} of ${formatAmount(item.limitMinor)}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
