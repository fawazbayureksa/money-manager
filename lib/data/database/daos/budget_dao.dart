import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'budget_dao.g.dart';

class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    required this.category,
    required this.spentMinor,
  });

  final Budget budget;
  final Category? category;
  final int spentMinor;

  int get limitMinor => budget.amountMinor;
  bool get isOverall => category == null;

  double get ratio => limitMinor <= 0 ? 0.0 : spentMinor / limitMinor;

  bool get isWarning => ratio >= 0.8 && ratio < 1.0;

  bool get isExceeded => ratio >= 1.0;

  int get remainingMinor => limitMinor - spentMinor;
}

@DriftAccessor(tables: [Budgets, Categories, Transactions])
class BudgetDao extends DatabaseAccessor<AppDatabase> with _$BudgetDaoMixin {
  BudgetDao(super.db);

  Stream<List<BudgetProgress>> watchMonthlyBudgetProgress(DateTime monthAnchor) {
    final monthStart = DateTime(monthAnchor.year, monthAnchor.month, 1);
    final nextMonthStart = DateTime(monthAnchor.year, monthAnchor.month + 1, 1);

    return customSelect(
      '''
      SELECT
        b.id AS b_id,
        b.category_id AS b_category_id,
        b.amount_minor AS b_amount_minor,
        b.created_at AS b_created_at,
        b.updated_at AS b_updated_at,
        c.id AS c_id,
        c.name AS c_name,
        c.category_type AS c_category_type,
        c.icon_code_point AS c_icon_code_point,
        c.color_value AS c_color_value,
        c.is_system_default AS c_is_system_default,
        c.is_archived AS c_is_archived,
        c.sort_order AS c_sort_order,
        COALESCE(
          (
            SELECT SUM(t.amount_minor)
            FROM transactions t
            WHERE t.tx_type = 'expense'
              AND t.transaction_date >= ?
              AND t.transaction_date < ?
              AND (b.category_id IS NULL OR t.category_id = b.category_id)
          ),
          0
        ) AS spent_minor
      FROM budgets b
      LEFT JOIN categories c ON c.id = b.category_id
      ORDER BY
        CASE WHEN b.category_id IS NULL THEN 0 ELSE 1 END,
        CAST(spent_minor AS REAL) / NULLIF(b.amount_minor, 0) DESC,
        c.sort_order ASC,
        c.name ASC
      ''',
      variables: [
        Variable.withDateTime(monthStart),
        Variable.withDateTime(nextMonthStart),
      ],
      readsFrom: {budgets, categories, transactions},
    ).watch().map((rows) {
      return rows.map((row) {
        final budget = Budget(
          id: row.read<int>('b_id'),
          categoryId: row.readNullable<int>('b_category_id'),
          amountMinor: row.read<int>('b_amount_minor'),
          createdAt: row.read<DateTime>('b_created_at'),
          updatedAt: row.read<DateTime>('b_updated_at'),
        );
        final catId = row.readNullable<int>('c_id');
        final category = catId == null
            ? null
            : Category(
                id: catId,
                name: row.read<String>('c_name'),
                categoryType: row.read<String>('c_category_type'),
                iconCodePoint: row.read<int>('c_icon_code_point'),
                colorValue: row.read<int>('c_color_value'),
                isSystemDefault: row.read<bool>('c_is_system_default'),
                isArchived: row.read<bool>('c_is_archived'),
                sortOrder: row.read<int>('c_sort_order'),
              );
        return BudgetProgress(
          budget: budget,
          category: category,
          spentMinor: row.read<int>('spent_minor'),
        );
      }).toList();
    });
  }

  Future<int> upsertBudget({
    int? categoryId,
    required int amountMinor,
  }) async {
    final query = select(budgets)
      ..where(
        (b) => categoryId == null
            ? b.categoryId.isNull()
            : b.categoryId.equals(categoryId),
      );
    final existing = await query.getSingleOrNull();
    final now = DateTime.now();
    if (existing != null) {
      await (update(budgets)..where((b) => b.id.equals(existing.id))).write(
        BudgetsCompanion(
          amountMinor: Value(amountMinor),
          updatedAt: Value(now),
        ),
      );
      return existing.id;
    }
    return into(budgets).insert(
      BudgetsCompanion.insert(
        categoryId: Value(categoryId),
        amountMinor: amountMinor,
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<int> deleteBudget(int id) {
    return (delete(budgets)..where((b) => b.id.equals(id))).go();
  }
}
