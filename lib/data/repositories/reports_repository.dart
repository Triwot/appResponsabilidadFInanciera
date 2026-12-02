import '../../core/constants/db_constants.dart';
import '../../core/utils/formatters.dart';
import '../local/app_database.dart';
import '../models/models.dart';
import 'finance_repository.dart';

/// Períodos disponibles en el módulo de Reportes y Analítica.
enum ReportPeriod { day, week, month, year }

/// Rango de fechas calculado para un [ReportPeriod] dado.
class ReportDateRange {
  const ReportDateRange({
    required this.period,
    required this.startInclusive,
    required this.endExclusive,
    required this.label,
  });

  final ReportPeriod period;
  final DateTime startInclusive;
  final DateTime endExclusive;
  final String label;
}

/// Desglose de gasto de una subcategoría dentro de su categoría padre.
class SubcategoryExpenseBreakdown {
  const SubcategoryExpenseBreakdown({
    this.subcategoryId,
    required this.name,
    required this.totalAmount,
    required this.percentageOfCategory,
    required this.transactionCount,
  });

  final String? subcategoryId;
  final String name;
  final double totalAmount;
  final double percentageOfCategory;
  final int transactionCount;
}

/// Reporte acumulado de gastos para una categoría con drill-down de subcategorías.
class CategoryExpenseReport {
  const CategoryExpenseReport({
    required this.categoryId,
    required this.categoryName,
    required this.iconName,
    required this.colorHex,
    required this.isAntExpense,
    required this.totalAmount,
    required this.percentage,
    required this.subcategories,
    required this.transactions,
  });

  final String categoryId;
  final String categoryName;
  final String iconName;
  final String colorHex;
  final bool isAntExpense;
  final double totalAmount;
  final double percentage;
  final List<SubcategoryExpenseBreakdown> subcategories;
  final List<TransactionWithDetails> transactions;
}

/// Consolidado analítico de un período seleccionado.
class PeriodReport {
  const PeriodReport({
    required this.range,
    required this.totalIncome,
    required this.totalExpense,
    required this.netBalance,
    required this.antExpenseTotal,
    required this.antExpensePercentage,
    required this.antExpenseCount,
    required this.categoryBreakdown,
  });

  final ReportDateRange range;
  final double totalIncome;
  final double totalExpense;
  final double netBalance;
  final double antExpenseTotal;
  final double antExpensePercentage;
  final int antExpenseCount;
  final List<CategoryExpenseReport> categoryBreakdown;
}

/// Repositorio de analítica financiera por período, categorías, subcategorías y gastos hormiga.
class ReportsRepository {
  ReportsRepository(this._appDb);

  final AppDatabase _appDb;

  static const List<String> _monthNames = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  /// Calcula el rango [startInclusive, endExclusive) en hora local y su etiqueta legible.
  static ReportDateRange computeRange(
    ReportPeriod period,
    DateTime anchorDate, {
    DateTime? now,
  }) {
    final local = anchorDate.toLocal();
    final ref = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ref.year, ref.month, ref.day);

    switch (period) {
      case ReportPeriod.day:
        final start = DateTime(local.year, local.month, local.day);
        final end = start.add(const Duration(days: 1));
        final diff = today.difference(start).inDays;
        final prefix = diff == 0
            ? 'Hoy · '
            : (diff == 1 ? 'Ayer · ' : '');
        return ReportDateRange(
          period: period,
          startInclusive: start,
          endExclusive: end,
          label: '$prefix${AppFormatters.formatShortDate(start)}',
        );

      case ReportPeriod.week:
        final start = DateTime(
          local.year,
          local.month,
          local.day,
        ).subtract(Duration(days: local.weekday - 1));
        final end = start.add(const Duration(days: 7));
        final lastDay = end.subtract(const Duration(days: 1));
        return ReportDateRange(
          period: period,
          startInclusive: start,
          endExclusive: end,
          label:
              '${_twoDigits(start.day)}/${_twoDigits(start.month)} – ${AppFormatters.formatShortDate(lastDay)}',
        );

      case ReportPeriod.month:
        final start = DateTime(local.year, local.month, 1);
        final end = DateTime(local.year, local.month + 1, 1);
        return ReportDateRange(
          period: period,
          startInclusive: start,
          endExclusive: end,
          label: '${_monthNames[start.month - 1]} ${start.year}',
        );

      case ReportPeriod.year:
        final start = DateTime(local.year, 1, 1);
        final end = DateTime(local.year + 1, 1, 1);
        return ReportDateRange(
          period: period,
          startInclusive: start,
          endExclusive: end,
          label: 'Año ${start.year}',
        );
    }
  }

  /// Desplaza la fecha ancla en [delta] períodos (-1 anterior, +1 siguiente).
  static DateTime shiftAnchor(
    ReportPeriod period,
    DateTime anchorDate,
    int delta,
  ) {
    final local = anchorDate.toLocal();
    return switch (period) {
      ReportPeriod.day => DateTime(local.year, local.month, local.day + delta),
      ReportPeriod.week => DateTime(
        local.year,
        local.month,
        local.day + (delta * 7),
      ),
      ReportPeriod.month => DateTime(local.year, local.month + delta, 1),
      ReportPeriod.year => DateTime(local.year + delta, 1, 1),
    };
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  /// Genera el reporte completo del período desde SQLite.
  Future<PeriodReport> getPeriodReport({
    required ReportPeriod period,
    required DateTime anchorDate,
    DateTime? now,
  }) async {
    final range = computeRange(period, anchorDate, now: now);
    final db = await _appDb.database;

    // Margen de +-1 día en la consulta SQL para filtrar luego por hora local exacta.
    final minIso = AppFormatters.toUtcIso(
      range.startInclusive.subtract(const Duration(days: 1)),
    );
    final maxIso = AppFormatters.toUtcIso(
      range.endExclusive.add(const Duration(days: 1)),
    );

    final rows = await db.rawQuery(
      '''
      SELECT
        t.*,
        c.name AS category_name,
        c.icon_name AS category_icon_name,
        c.color_hex AS category_color_hex,
        c.is_ant_expense AS category_is_ant_expense,
        s.name AS subcategory_name,
        s.is_ant_expense AS subcategory_is_ant_expense,
        a.name AS account_name
      FROM ${DbConstants.tableTransactions} t
      INNER JOIN ${DbConstants.tableCategories} c ON c.id = t.category_id
      LEFT JOIN ${DbConstants.tableSubcategories} s ON s.id = t.subcategory_id
      INNER JOIN ${DbConstants.tableAccounts} a ON a.id = t.account_id
      WHERE t.sync_status != '${DbConstants.syncDeleted}'
        AND t.date >= ?
        AND t.date <= ?
      ORDER BY t.date DESC, t.updated_at DESC
    ''',
      [minIso, maxIso],
    );

    var totalIncome = 0.0;
    var totalExpense = 0.0;
    var antExpenseTotal = 0.0;
    var antExpenseCount = 0;

    final groupedExpenses = <String, List<TransactionWithDetails>>{};
    final categoryAntFlags = <String, bool>{};

    for (final row in rows) {
      final tx = TransactionModel.fromMap(row);
      final localDate = tx.date.toLocal();
      if (localDate.isBefore(range.startInclusive) ||
          !localDate.isBefore(range.endExclusive)) {
        continue;
      }

      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
        continue;
      }

      final isCatAnt = ModelCodec.parseBool(row['category_is_ant_expense']);
      final isSubAnt = ModelCodec.parseBool(row['subcategory_is_ant_expense']);
      final isAnt = isCatAnt || isSubAnt;

      final details = TransactionWithDetails(
        transaction: tx,
        categoryName: row['category_name'] as String,
        categoryIconName: row['category_icon_name'] as String,
        categoryColorHex: row['category_color_hex'] as String,
        isAntExpense: isAnt,
        accountName: row['account_name'] as String,
        subcategoryName: row['subcategory_name'] as String?,
      );

      totalExpense += tx.amount;
      if (isAnt) {
        antExpenseTotal += tx.amount;
        antExpenseCount++;
      }

      categoryAntFlags[tx.categoryId] = isCatAnt;
      groupedExpenses.putIfAbsent(tx.categoryId, () => []).add(details);
    }

    final categories = <CategoryExpenseReport>[];
    for (final entry in groupedExpenses.entries) {
      final txs = entry.value;
      final first = txs.first;
      final catTotal = txs.fold<double>(
        0.0,
        (sum, item) => sum + item.transaction.amount,
      );

      // Agrupar subcategorías dentro de esta categoría.
      final subBuckets = <String, _SubBucket>{};
      for (final item in txs) {
        final subId = item.transaction.subcategoryId;
        final key = subId ?? '__none__';
        final label = item.subcategoryName ?? 'Sin subcategoría';
        final bucket = subBuckets.putIfAbsent(
          key,
          () => _SubBucket(subcategoryId: subId, name: label),
        );
        bucket.totalAmount += item.transaction.amount;
        bucket.count++;
      }

      final subcategories =
          subBuckets.values
              .map(
                (b) => SubcategoryExpenseBreakdown(
                  subcategoryId: b.subcategoryId,
                  name: b.name,
                  totalAmount: b.totalAmount,
                  percentageOfCategory: catTotal > 0
                      ? (b.totalAmount / catTotal) * 100
                      : 0.0,
                  transactionCount: b.count,
                ),
              )
              .toList()
            ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

      categories.add(
        CategoryExpenseReport(
          categoryId: entry.key,
          categoryName: first.categoryName,
          iconName: first.categoryIconName,
          colorHex: first.categoryColorHex,
          isAntExpense: categoryAntFlags[entry.key] ?? false,
          totalAmount: catTotal,
          percentage: totalExpense > 0 ? (catTotal / totalExpense) * 100 : 0.0,
          subcategories: subcategories,
          transactions: txs,
        ),
      );
    }

    categories.sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return PeriodReport(
      range: range,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      netBalance: totalIncome - totalExpense,
      antExpenseTotal: antExpenseTotal,
      antExpensePercentage: totalExpense > 0
          ? (antExpenseTotal / totalExpense) * 100
          : 0.0,
      antExpenseCount: antExpenseCount,
      categoryBreakdown: categories,
    );
  }
}

class _SubBucket {
  _SubBucket({required this.subcategoryId, required this.name});

  final String? subcategoryId;
  final String name;
  double totalAmount = 0.0;
  int count = 0;
}
