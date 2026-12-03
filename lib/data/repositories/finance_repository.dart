import 'package:uuid/uuid.dart';

import '../../core/constants/db_constants.dart';
import '../../core/utils/formatters.dart';
import '../local/app_database.dart';
import '../models/models.dart';

/// Saldo calculado de una cuenta en Bolivianos.
class AccountBalance {
  const AccountBalance({required this.account, required this.balance});

  final Account account;
  final double balance;
}

/// Acumulados de gastos por períodos clave del Dashboard.
class ExpensePeriodTotals {
  const ExpensePeriodTotals({
    required this.today,
    required this.week,
    required this.month,
    required this.year,
  });

  final double today;
  final double week;
  final double month;
  final double year;
}

/// Resumen de préstamos pendientes por cobrar para la tarjeta de alerta.
class LoanSummary {
  const LoanSummary({required this.totalOwed, required this.personCount});

  final double totalOwed;
  final int personCount;
}

/// Transacción enriquecida con su categoría, subcategoría y cuenta.
class TransactionWithDetails {
  const TransactionWithDetails({
    required this.transaction,
    required this.categoryName,
    required this.categoryIconName,
    required this.categoryColorHex,
    required this.isAntExpense,
    required this.accountName,
    this.subcategoryName,
  });

  final TransactionModel transaction;
  final String categoryName;
  final String categoryIconName;
  final String categoryColorHex;
  final bool isAntExpense;
  final String accountName;
  final String? subcategoryName;
}

/// Transferencia enriquecida con los nombres de cuenta origen y destino.
class TransferWithDetails {
  const TransferWithDetails({
    required this.transfer,
    required this.fromAccountName,
    required this.toAccountName,
  });

  final Transfer transfer;
  final String fromAccountName;
  final String toAccountName;
}

/// Snapshot consolidado para renderizar el Dashboard al instante desde SQLite.
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.accountBalances,
    required this.totalBalance,
    required this.expenses,
    required this.loanSummary,
    required this.recentTransactions,
    this.recentTransfers = const [],
  });

  final List<AccountBalance> accountBalances;
  final double totalBalance;
  final ExpensePeriodTotals expenses;
  final LoanSummary loanSummary;
  final List<TransactionWithDetails> recentTransactions;
  final List<TransferWithDetails> recentTransfers;
}

/// Repositorio principal para cuentas, categorías, subcategorías y movimientos.
class FinanceRepository {
  FinanceRepository(this._appDb, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _appDb;
  final Uuid _uuid;

  Future<List<Account>> getAccounts() => _appDb.getActiveAccounts();

  Future<List<Category>> getCategories({TransactionType? type}) =>
      _appDb.getActiveCategories(type: type);

  Future<List<Subcategory>> getSubcategories({String? categoryId}) =>
      _appDb.getActiveSubcategories(categoryId: categoryId);

  /// Calcula el saldo actual de cada cuenta directamente desde SQLite.
  Future<List<AccountBalance>> getAccountBalances() async {
    final db = await _appDb.database;
    final rows = await db.rawQuery('''
      SELECT
        a.*,
        (
          a.initial_balance
          + COALESCE((
              SELECT SUM(t.amount)
              FROM ${DbConstants.tableTransactions} t
              WHERE t.account_id = a.id
                AND t.type = 'income'
                AND t.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
          - COALESCE((
              SELECT SUM(t.amount)
              FROM ${DbConstants.tableTransactions} t
              WHERE t.account_id = a.id
                AND t.type = 'expense'
                AND t.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
          - COALESCE((
              SELECT SUM(l.total_amount)
              FROM ${DbConstants.tableLoans} l
              WHERE l.account_id = a.id
                AND l.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
          + COALESCE((
              SELECT SUM(lp.amount)
              FROM ${DbConstants.tableLoanPayments} lp
              WHERE lp.account_id = a.id
                AND lp.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
          - COALESCE((
              SELECT SUM(tr.amount)
              FROM ${DbConstants.tableTransfers} tr
              WHERE tr.from_account_id = a.id
                AND tr.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
          + COALESCE((
              SELECT SUM(tr.amount)
              FROM ${DbConstants.tableTransfers} tr
              WHERE tr.to_account_id = a.id
                AND tr.sync_status != '${DbConstants.syncDeleted}'
            ), 0)
        ) AS current_balance
      FROM ${DbConstants.tableAccounts} a
      WHERE a.sync_status != '${DbConstants.syncDeleted}'
      ORDER BY a.id ASC
    ''');

    return rows.map((row) {
      final account = Account.fromMap(row);
      final balance = ModelCodec.parseDouble(row['current_balance']);
      return AccountBalance(account: account, balance: balance);
    }).toList();
  }

  /// Obtiene el resumen de préstamos activos (`pending` o `partial`).
  Future<LoanSummary> getLoanSummary() async {
    final db = await _appDb.database;
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(MAX(0, total_amount - paid_amount)), 0) AS total_owed,
        COUNT(DISTINCT LOWER(TRIM(person_name))) AS person_count
      FROM ${DbConstants.tableLoans}
      WHERE sync_status != '${DbConstants.syncDeleted}'
        AND status != '${LoanStatus.paid.value}'
        AND total_amount > paid_amount
    ''');

    if (rows.isEmpty) {
      return const LoanSummary(totalOwed: 0, personCount: 0);
    }
    final row = rows.first;
    return LoanSummary(
      totalOwed: ModelCodec.parseDouble(row['total_owed']),
      personCount: (row['person_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Calcula los gastos acumulados de Hoy, Esta Semana, Este Mes y Este Año.
  Future<ExpensePeriodTotals> getExpensePeriodTotals({DateTime? now}) async {
    final db = await _appDb.database;
    final ref = (now ?? DateTime.now()).toLocal();

    final startOfDay = DateTime(ref.year, ref.month, ref.day);
    final startOfTomorrow = startOfDay.add(const Duration(days: 1));
    final startOfWeek = startOfDay.subtract(Duration(days: ref.weekday - 1));
    final startOfNextWeek = startOfWeek.add(const Duration(days: 7));
    final startOfMonth = DateTime(ref.year, ref.month, 1);
    final startOfNextMonth = DateTime(ref.year, ref.month + 1, 1);
    final startOfYear = DateTime(ref.year, 1, 1);
    final startOfNextYear = DateTime(ref.year + 1, 1, 1);

    // Se consulta el rango amplio [startOfYear - 1d, startOfNextYear + 1d] en SQLite
    // y se clasifica por fecha local exacta para evitar desfasajes de zona horaria.
    final minIso = AppFormatters.toUtcIso(
      startOfYear.subtract(const Duration(days: 1)),
    );
    final maxIso = AppFormatters.toUtcIso(
      startOfNextYear.add(const Duration(days: 1)),
    );

    final rows = await db.query(
      DbConstants.tableTransactions,
      columns: ['amount', 'date'],
      where:
          "${DbConstants.colSyncStatus} != ? AND type = ? AND date >= ? AND date <= ?",
      whereArgs: [
        DbConstants.syncDeleted,
        TransactionType.expense.value,
        minIso,
        maxIso,
      ],
    );

    var todaySum = 0.0;
    var weekSum = 0.0;
    var monthSum = 0.0;
    var yearSum = 0.0;

    for (final row in rows) {
      final amount = ModelCodec.parseDouble(row['amount']);
      final localDate = ModelCodec.parseDateTime(row['date']);

      if (_inRange(localDate, startOfDay, startOfTomorrow)) {
        todaySum += amount;
      }
      if (_inRange(localDate, startOfWeek, startOfNextWeek)) {
        weekSum += amount;
      }
      if (_inRange(localDate, startOfMonth, startOfNextMonth)) {
        monthSum += amount;
      }
      if (_inRange(localDate, startOfYear, startOfNextYear)) {
        yearSum += amount;
      }
    }

    return ExpensePeriodTotals(
      today: todaySum,
      week: weekSum,
      month: monthSum,
      year: yearSum,
    );
  }

  bool _inRange(DateTime value, DateTime startInclusive, DateTime endExclusive) {
    return !value.isBefore(startInclusive) && value.isBefore(endExclusive);
  }

  /// Obtiene los últimos movimientos enriquecidos con categoría, subcategoría y cuenta.
  Future<List<TransactionWithDetails>> getRecentTransactions({
    int limit = 20,
  }) async {
    final db = await _appDb.database;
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
      ORDER BY t.date DESC, t.updated_at DESC
      LIMIT ?
    ''',
      [limit],
    );

    return rows.map((row) {
      final tx = TransactionModel.fromMap(row);
      final isCatAnt = ModelCodec.parseBool(row['category_is_ant_expense']);
      final isSubAnt = ModelCodec.parseBool(row['subcategory_is_ant_expense']);
      return TransactionWithDetails(
        transaction: tx,
        categoryName: row['category_name'] as String,
        categoryIconName: row['category_icon_name'] as String,
        categoryColorHex: row['category_color_hex'] as String,
        isAntExpense: isCatAnt || isSubAnt,
        accountName: row['account_name'] as String,
        subcategoryName: row['subcategory_name'] as String?,
      );
    }).toList();
  }

  /// Carga todo el estado del Dashboard en paralelo desde SQLite.
  Future<DashboardSnapshot> getDashboardSnapshot({
    DateTime? now,
    int recentLimit = 20,
  }) async {
    final results = await Future.wait([
      getAccountBalances(),
      getExpensePeriodTotals(now: now),
      getLoanSummary(),
      getRecentTransactions(limit: recentLimit),
      getRecentTransfers(limit: recentLimit),
    ]);

    final balances = results[0] as List<AccountBalance>;
    final totalBalance = balances.fold<double>(
      0.0,
      (sum, item) => sum + item.balance,
    );

    return DashboardSnapshot(
      accountBalances: balances,
      totalBalance: totalBalance,
      expenses: results[1] as ExpensePeriodTotals,
      loanSummary: results[2] as LoanSummary,
      recentTransactions: results[3] as List<TransactionWithDetails>,
      recentTransfers: results[4] as List<TransferWithDetails>,
    );
  }

  /// Obtiene las transferencias recientes con nombres de cuenta origen/destino.
  Future<List<TransferWithDetails>> getRecentTransfers({int limit = 20}) async {
    final db = await _appDb.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        tr.*,
        fa.name AS from_account_name,
        ta.name AS to_account_name
      FROM ${DbConstants.tableTransfers} tr
      INNER JOIN ${DbConstants.tableAccounts} fa ON fa.id = tr.from_account_id
      INNER JOIN ${DbConstants.tableAccounts} ta ON ta.id = tr.to_account_id
      WHERE tr.sync_status != '${DbConstants.syncDeleted}'
      ORDER BY tr.date DESC, tr.updated_at DESC
      LIMIT ?
    ''',
      [limit],
    );

    return rows
        .map(
          (row) => TransferWithDetails(
            transfer: Transfer.fromMap(row),
            fromAccountName: row['from_account_name'] as String,
            toAccountName: row['to_account_name'] as String,
          ),
        )
        .toList();
  }

  /// Registra una transferencia / cambio entre cuentas propias (`pending` para sync).
  /// No afecta gastos, ingresos, reportes ni presupuesto.
  Future<Transfer> createTransfer({
    required String fromAccountId,
    required String toAccountId,
    required double amount,
    String? note,
    DateTime? date,
  }) async {
    if (fromAccountId == toAccountId) {
      throw ArgumentError('La cuenta de origen y destino deben ser distintas.');
    }
    if (amount <= 0) {
      throw ArgumentError('El monto de la transferencia debe ser mayor a cero.');
    }

    final db = await _appDb.database;
    final trimmedNote = note?.trim();
    final transfer = Transfer(
      id: _uuid.v4(),
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      amount: amount,
      note: (trimmedNote == null || trimmedNote.isEmpty) ? null : trimmedNote,
      date: (date ?? DateTime.now()).toUtc(),
      syncStatus: SyncStatus.pending,
      updatedAt: DateTime.now().toUtc(),
    );
    await db.insert(DbConstants.tableTransfers, transfer.toMap());
    return transfer;
  }

  /// Marca una transferencia como eliminada (`sync_status = 'deleted'`).
  Future<void> softDeleteTransfer(String transferId) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableTransfers,
      {
        DbConstants.colSyncStatus: DbConstants.syncDeleted,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [transferId],
    );
  }

  /// Registra al instante una nueva transacción en SQLite marcada como `pending`.
  Future<TransactionModel> createTransaction({
    required TransactionType type,
    required double amount,
    required String categoryId,
    String? subcategoryId,
    required String accountId,
    String? note,
    DateTime? date,
  }) async {
    final db = await _appDb.database;
    final nowUtc = DateTime.now().toUtc();
    final trimmedNote = note?.trim();

    final tx = TransactionModel(
      id: _uuid.v4(),
      type: type,
      amount: amount,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      accountId: accountId,
      note: (trimmedNote == null || trimmedNote.isEmpty) ? null : trimmedNote,
      date: (date ?? DateTime.now()).toUtc(),
      syncStatus: SyncStatus.pending,
      updatedAt: nowUtc,
    );

    await db.insert(DbConstants.tableTransactions, tx.toMap());
    return tx;
  }

  /// Marca una transacción como eliminada (`sync_status = 'deleted'`) para propagar en sync.
  Future<void> softDeleteTransaction(String transactionId) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableTransactions,
      {
        DbConstants.colSyncStatus: DbConstants.syncDeleted,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [transactionId],
    );
  }

  /// Crea una subcategoría al vuelo desde el Registro Rápido o Gestión.
  Future<Subcategory> createSubcategory({
    required String categoryId,
    required String name,
    bool isAntExpense = false,
  }) async {
    final db = await _appDb.database;
    final nowUtc = DateTime.now().toUtc();
    final sub = Subcategory(
      id: _uuid.v4(),
      categoryId: categoryId,
      name: name.trim(),
      isAntExpense: isAntExpense,
      syncStatus: SyncStatus.pending,
      updatedAt: nowUtc,
    );
    await db.insert(DbConstants.tableSubcategories, sub.toMap());
    return sub;
  }

  /// Actualiza una subcategoría existente y la marca `pending` para sincronizar.
  Future<void> updateSubcategory({
    required String id,
    required String name,
    required bool isAntExpense,
  }) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableSubcategories,
      {
        'name': name.trim(),
        'is_ant_expense': isAntExpense ? 1 : 0,
        DbConstants.colSyncStatus: DbConstants.syncPending,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// Marca una subcategoría como eliminada (`sync_status = 'deleted'`).
  Future<void> softDeleteSubcategory(String subcategoryId) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableSubcategories,
      {
        DbConstants.colSyncStatus: DbConstants.syncDeleted,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [subcategoryId],
    );
  }

  /// Crea una nueva categoría personalizada.
  Future<Category> createCategory({
    required String name,
    required TransactionType type,
    required String iconName,
    required String colorHex,
    bool isAntExpense = false,
  }) async {
    final db = await _appDb.database;
    final nowUtc = DateTime.now().toUtc();
    final category = Category(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      iconName: iconName,
      colorHex: colorHex,
      isAntExpense: isAntExpense,
      syncStatus: SyncStatus.pending,
      updatedAt: nowUtc,
    );
    await db.insert(DbConstants.tableCategories, category.toMap());
    return category;
  }

  /// Edita una categoría existente y la marca `pending` para sincronizar.
  Future<void> updateCategory({
    required String id,
    required String name,
    required TransactionType type,
    required String iconName,
    required String colorHex,
    required bool isAntExpense,
  }) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableCategories,
      {
        'name': name.trim(),
        'type': type.value,
        'icon_name': iconName,
        'color_hex': colorHex,
        'is_ant_expense': isAntExpense ? 1 : 0,
        DbConstants.colSyncStatus: DbConstants.syncPending,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// Marca una categoría y sus subcategorías activas como `deleted` atómicamente.
  Future<void> softDeleteCategory(String categoryId) async {
    final db = await _appDb.database;
    final updatedAtIso = AppFormatters.toUtcIso(DateTime.now());
    await db.transaction((txn) async {
      await txn.update(
        DbConstants.tableSubcategories,
        {
          DbConstants.colSyncStatus: DbConstants.syncDeleted,
          DbConstants.colUpdatedAt: updatedAtIso,
        },
        where: 'category_id = ? AND ${DbConstants.colSyncStatus} != ?',
        whereArgs: [categoryId, DbConstants.syncDeleted],
      );
      await txn.update(
        DbConstants.tableCategories,
        {
          DbConstants.colSyncStatus: DbConstants.syncDeleted,
          DbConstants.colUpdatedAt: updatedAtIso,
        },
        where: '${DbConstants.colId} = ?',
        whereArgs: [categoryId],
      );
    });
  }

  /// Actualiza el saldo inicial de una cuenta (`Efectivo` o `Banco / QR`).
  Future<void> updateAccountInitialBalance({
    required String accountId,
    required double initialBalance,
  }) async {
    final db = await _appDb.database;
    await db.update(
      DbConstants.tableAccounts,
      {
        'initial_balance': initialBalance,
        DbConstants.colSyncStatus: DbConstants.syncPending,
        DbConstants.colUpdatedAt: AppFormatters.toUtcIso(DateTime.now()),
      },
      where: '${DbConstants.colId} = ?',
      whereArgs: [accountId],
    );
  }
}
