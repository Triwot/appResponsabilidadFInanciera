import 'package:uuid/uuid.dart';

import '../../core/constants/db_constants.dart';
import '../../core/utils/formatters.dart';
import '../local/app_database.dart';
import '../models/models.dart';

/// Abono individual enriquecido con el nombre de la cuenta receptora.
class LoanPaymentWithAccount {
  const LoanPaymentWithAccount({
    required this.payment,
    required this.accountName,
  });

  final LoanPayment payment;
  final String accountName;
}

/// Préstamo enriquecido con cuenta de origen e historial de abonos.
class LoanWithDetails {
  const LoanWithDetails({
    required this.loan,
    required this.accountName,
    required this.payments,
  });

  final Loan loan;
  final String accountName;
  final List<LoanPaymentWithAccount> payments;
}

/// Repositorio atómico en SQLite para gestión de préstamos y abonos.
class LoanRepository {
  LoanRepository(this._appDb, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _appDb;
  final Uuid _uuid;

  /// Obtiene todos los préstamos activos junto con sus abonos y cuentas.
  Future<List<LoanWithDetails>> getLoansWithPayments() async {
    final db = await _appDb.database;

    final loanRows = await db.rawQuery('''
      SELECT l.*, a.name AS account_name
      FROM ${DbConstants.tableLoans} l
      INNER JOIN ${DbConstants.tableAccounts} a ON a.id = l.account_id
      WHERE l.sync_status != '${DbConstants.syncDeleted}'
      ORDER BY l.loan_date DESC, l.updated_at DESC
    ''');

    final paymentRows = await db.rawQuery('''
      SELECT lp.*, a.name AS account_name
      FROM ${DbConstants.tableLoanPayments} lp
      INNER JOIN ${DbConstants.tableAccounts} a ON a.id = lp.account_id
      WHERE lp.sync_status != '${DbConstants.syncDeleted}'
      ORDER BY lp.payment_date DESC, lp.updated_at DESC
    ''');

    final paymentsByLoan = <String, List<LoanPaymentWithAccount>>{};
    for (final row in paymentRows) {
      final payment = LoanPayment.fromMap(row);
      paymentsByLoan
          .putIfAbsent(payment.loanId, () => [])
          .add(
            LoanPaymentWithAccount(
              payment: payment,
              accountName: row['account_name'] as String,
            ),
          );
    }

    return loanRows.map((row) {
      final loan = Loan.fromMap(row);
      return LoanWithDetails(
        loan: loan,
        accountName: row['account_name'] as String,
        payments: paymentsByLoan[loan.id] ?? const [],
      );
    }).toList();
  }

  /// Crea un préstamo y lo marca `pending` para sincronización.
  /// El saldo de [accountId] se descuenta automáticamente en el cálculo de cuentas.
  Future<Loan> createLoan({
    required String personName,
    required double totalAmount,
    required String accountId,
    String? reason,
    DateTime? loanDate,
    DateTime? dueDate,
  }) async {
    final cleanName = personName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('El nombre de la persona es obligatorio.');
    }
    if (totalAmount <= 0) {
      throw ArgumentError('El monto del préstamo debe ser mayor a cero.');
    }

    final db = await _appDb.database;
    final nowUtc = DateTime.now().toUtc();
    final trimmedReason = reason?.trim();

    final loan = Loan(
      id: _uuid.v4(),
      personName: cleanName,
      totalAmount: totalAmount,
      paidAmount: 0.0,
      reason: (trimmedReason == null || trimmedReason.isEmpty)
          ? null
          : trimmedReason,
      loanDate: (loanDate ?? DateTime.now()).toUtc(),
      dueDate: dueDate?.toUtc(),
      status: LoanStatus.pending,
      accountId: accountId,
      syncStatus: SyncStatus.pending,
      updatedAt: nowUtc,
    );

    await db.insert(DbConstants.tableLoans, loan.toMap());
    return loan;
  }

  /// Registra de forma atómica un abono parcial o pago total y actualiza el estado.
  /// El monto abonado se suma automáticamente al saldo de [accountId].
  Future<Loan> registerPayment({
    required String loanId,
    required double amount,
    required String accountId,
    DateTime? paymentDate,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('El monto del abono debe ser mayor a cero.');
    }

    final db = await _appDb.database;
    final nowUtc = DateTime.now().toUtc();

    return db.transaction((txn) async {
      final existingRows = await txn.query(
        DbConstants.tableLoans,
        where: '${DbConstants.colId} = ? AND ${DbConstants.colSyncStatus} != ?',
        whereArgs: [loanId, DbConstants.syncDeleted],
        limit: 1,
      );
      if (existingRows.isEmpty) {
        throw StateError('El préstamo seleccionado no existe.');
      }

      final current = Loan.fromMap(existingRows.first);
      final remaining = current.remainingAmount;
      if (remaining <= 0 || current.status == LoanStatus.paid) {
        throw StateError('Este préstamo ya se encuentra pagado.');
      }
      if (amount > remaining + 0.01) {
        throw ArgumentError(
          'El abono supera el saldo pendiente (${AppFormatters.formatCurrency(remaining)}).',
        );
      }

      final effectiveAmount = amount > remaining ? remaining : amount;
      final rawPaid = current.paidAmount + effectiveAmount;
      final isFullyPaid = (current.totalAmount - rawPaid) <= 0.009;
      final nextPaid = isFullyPaid ? current.totalAmount : rawPaid;
      final nextStatus = computeLoanStatus(
        totalAmount: current.totalAmount,
        paidAmount: nextPaid,
      );

      final payment = LoanPayment(
        id: _uuid.v4(),
        loanId: loanId,
        amount: effectiveAmount,
        paymentDate: (paymentDate ?? DateTime.now()).toUtc(),
        accountId: accountId,
        syncStatus: SyncStatus.pending,
        updatedAt: nowUtc,
      );

      await txn.insert(DbConstants.tableLoanPayments, payment.toMap());

      final updatedLoan = current.copyWith(
        paidAmount: nextPaid,
        status: nextStatus,
        syncStatus: SyncStatus.pending,
        updatedAt: nowUtc,
      );

      await txn.update(
        DbConstants.tableLoans,
        updatedLoan.toMap(),
        where: '${DbConstants.colId} = ?',
        whereArgs: [loanId],
      );

      return updatedLoan;
    });
  }

  /// Elimina lógicamente un préstamo y sus abonos dentro de una transacción atómica.
  Future<void> softDeleteLoan(String loanId) async {
    final db = await _appDb.database;
    final updatedAtIso = AppFormatters.toUtcIso(DateTime.now());

    await db.transaction((txn) async {
      await txn.update(
        DbConstants.tableLoanPayments,
        {
          DbConstants.colSyncStatus: DbConstants.syncDeleted,
          DbConstants.colUpdatedAt: updatedAtIso,
        },
        where: 'loan_id = ? AND ${DbConstants.colSyncStatus} != ?',
        whereArgs: [loanId, DbConstants.syncDeleted],
      );

      await txn.update(
        DbConstants.tableLoans,
        {
          DbConstants.colSyncStatus: DbConstants.syncDeleted,
          DbConstants.colUpdatedAt: updatedAtIso,
        },
        where: '${DbConstants.colId} = ?',
        whereArgs: [loanId],
      );
    });
  }

  /// Calcula el estado del préstamo según el total y lo abonado.
  static LoanStatus computeLoanStatus({
    required double totalAmount,
    required double paidAmount,
  }) {
    if (paidAmount <= 0) return LoanStatus.pending;
    if ((totalAmount - paidAmount) <= 0.009) return LoanStatus.paid;
    return LoanStatus.partial;
  }
}
