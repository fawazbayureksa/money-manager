import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';

class AppModeOnboardingSheet extends ConsumerStatefulWidget {
  const AppModeOnboardingSheet({
    super.key,
    this.isFirstInstall = true,
  });

  final bool isFirstInstall;

  @override
  ConsumerState<AppModeOnboardingSheet> createState() =>
      _AppModeOnboardingSheetState();
}

class _AppModeOnboardingSheetState
    extends ConsumerState<AppModeOnboardingSheet> {
  static const Color _lightTeal = Color(0xFF00686C);
  static const Color _lightTealSoft = Color(0xFFE6F3F3);
  static const Color _lightCharcoal = Color(0xFF232323);
  static const Color _lightBodyGrey = Color(0xFF555B65);
  static const Color _lightDotInactive = Color(0xFFE0E0E0);
  static const Color _lightOffsetShadow = Color(0xFFEFEFEF);

  int _step = 0;
  late bool _selectedFullMode;

  @override
  void initState() {
    super.initState();
    _selectedFullMode = ref.read(settingsProvider).fullModeEnabled;
  }

  Future<void> _applyMode(bool fullMode) async {
    await ref
        .read(settingsProvider.notifier)
        .completeModeOnboarding(fullModeEnabled: fullMode);
    if (mounted) Navigator.of(context).pop();
  }

  void _handleSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -200 && _step < 2) {
      setState(() => _step += 1);
    } else if (velocity > 200 && _step > 0) {
      setState(() => _step -= 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final sheetBg = isDark ? colors.surfaceCard : Colors.white;
    final accent = isDark ? colors.income : _lightTeal;
    final accentSoft = isDark ? colors.incomeSoft : _lightTealSoft;
    final onAccent = isDark ? const Color(0xFF0F141E) : Colors.white;
    final headingColor = isDark ? const Color(0xFFF8FAFC) : _lightCharcoal;
    final bodyColor = isDark ? colors.mutedText : _lightBodyGrey;
    final inactiveDotColor = isDark ? colors.cardBorder : _lightDotInactive;
    final offsetShadowColor =
        isDark ? const Color(0xFF0B0F17) : _lightOffsetShadow;

    final (heading, body) = switch (_step) {
      0 => (
          widget.isFirstInstall
              ? 'Simple mode is on'
              : 'Two modes, one ledger',
          'Rexxflow starts with daily essentials: income, expenses, transfers, and wallet balances. Nothing extra gets in your way.',
        ),
      1 => (
          'Add planning tools anytime',
          'Turn on Full Mode when you need monthly budgets, recurring bill reminders, or savings targets. Your records stay intact whenever you switch.',
        ),
      _ => (
          'Pick how you start',
          'Select a mode below. You can change this switch anytime in Settings.',
        ),
    };

    final primaryLabel = _step < 2
        ? 'Next'
        : (_selectedFullMode ? 'Activate Full Mode' : 'Use Simple Mode');

    return Material(
      color: sheetBg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: _handleSwipe,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: _step < 2
                        ? TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: bodyColor,
                              minimumSize: const Size(56, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () => _applyMode(
                              widget.isFirstInstall
                                  ? false
                                  : _selectedFullMode,
                            ),
                            child: Text(
                              widget.isFirstInstall ? 'Skip' : 'Close',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : const SizedBox(height: 44),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Column(
                          key: ValueKey<int>(_step),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            if (_step == 0)
                              _EditorialPreviewStage(
                                tag: 'Active by default',
                                accent: accent,
                                accentSoft: accentSoft,
                                surface: sheetBg,
                                borderColor: inactiveDotColor,
                                shadowColor: offsetShadowColor,
                                headingColor: headingColor,
                                bodyColor: bodyColor,
                                rows: const [
                                  ('Home', 'Income, expenses & transfers'),
                                  ('Wallets', 'Cash, bank & e-wallet balances'),
                                  ('Reports', 'Category breakdown & backups'),
                                ],
                              )
                            else if (_step == 1)
                              _EditorialPreviewStage(
                                tag: 'Optional in Full Mode',
                                accent: accent,
                                accentSoft: accentSoft,
                                surface: sheetBg,
                                borderColor: inactiveDotColor,
                                shadowColor: offsetShadowColor,
                                headingColor: headingColor,
                                bodyColor: bodyColor,
                                showProgressBars: true,
                                rows: const [
                                  (
                                    'Monthly Budgets',
                                    'Overall & category spending limits',
                                  ),
                                  (
                                    'Recurring Bills',
                                    'Due-date reminders & quick pay',
                                  ),
                                  (
                                    'Savings Goals',
                                    'Target deadlines & progress bars',
                                  ),
                                ],
                              )
                            else
                              Column(
                                children: [
                                  _TypographicModeCard(
                                    title: 'Simple Mode (Lite)',
                                    statusLabel: !_selectedFullMode
                                        ? 'Selected'
                                        : 'Default',
                                    description:
                                        'Income, expenses, transfers, wallets, categories, reports, and backups.',
                                    selected: !_selectedFullMode,
                                    accent: accent,
                                    accentSoft: accentSoft,
                                    surface: sheetBg,
                                    borderColor: inactiveDotColor,
                                    headingColor: headingColor,
                                    bodyColor: bodyColor,
                                    onTap: () => setState(
                                      () => _selectedFullMode = false,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _TypographicModeCard(
                                    title: 'Full Mode',
                                    statusLabel: _selectedFullMode
                                        ? 'Selected'
                                        : 'All tools',
                                    description:
                                        'Adds monthly budgets, recurring bill reminders, and savings targets.',
                                    selected: _selectedFullMode,
                                    accent: accent,
                                    accentSoft: accentSoft,
                                    surface: sheetBg,
                                    borderColor: inactiveDotColor,
                                    headingColor: headingColor,
                                    bodyColor: bodyColor,
                                    onTap: () => setState(
                                      () => _selectedFullMode = true,
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 28),
                            Text(
                              heading,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                    color: headingColor,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                    letterSpacing: -0.3,
                                  ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              body,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: bodyColor,
                                    height: 1.5,
                                  ),
                            ),
                            const SizedBox(height: 28),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final active = _step == index;
                          return Semantics(
                            button: true,
                            selected: active,
                            label: 'Step ${index + 1} of 3',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _step = index),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 180),
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color:
                                          active ? accent : inactiveDotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: onAccent,
                              minimumSize: const Size(104, 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () {
                              if (_step < 2) {
                                setState(() => _step += 1);
                              } else {
                                _applyMode(_selectedFullMode);
                              }
                            },
                            child: Text(
                              primaryLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _EditorialPreviewStage extends StatelessWidget {
  const _EditorialPreviewStage({
    required this.tag,
    required this.accent,
    required this.accentSoft,
    required this.surface,
    required this.borderColor,
    required this.shadowColor,
    required this.headingColor,
    required this.bodyColor,
    required this.rows,
    this.showProgressBars = false,
  });

  final String tag;
  final Color accent;
  final Color accentSoft;
  final Color surface;
  final Color borderColor;
  final Color shadowColor;
  final Color headingColor;
  final Color bodyColor;
  final List<(String, String)> rows;
  final bool showProgressBars;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Stack(
        children: [
          Positioned.fill(
            child: Transform.translate(
              offset: const Offset(8, 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: shadowColor,
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accentSoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    tag,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) ...[
                    const SizedBox(height: 10),
                    Divider(height: 1, color: borderColor),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    rows[i].$1,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: headingColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rows[i].$2,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: bodyColor,
                        ),
                  ),
                  if (showProgressBars) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: switch (i) {
                          0 => 0.65,
                          1 => 0.40,
                          _ => 0.80,
                        },
                        minHeight: 5,
                        backgroundColor: borderColor,
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypographicModeCard extends StatelessWidget {
  const _TypographicModeCard({
    required this.title,
    required this.statusLabel,
    required this.description,
    required this.selected,
    required this.accent,
    required this.accentSoft,
    required this.surface,
    required this.borderColor,
    required this.headingColor,
    required this.bodyColor,
    required this.onTap,
  });

  final String title;
  final String statusLabel;
  final String description;
  final bool selected;
  final Color accent;
  final Color accentSoft;
  final Color surface;
  final Color borderColor;
  final Color headingColor;
  final Color bodyColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accentSoft : surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? accent : borderColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: headingColor,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: selected ? accent : borderColor,
                      ),
                    ),
                    child: Text(
                      statusLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: selected ? accent : bodyColor,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: bodyColor,
                      height: 1.45,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
