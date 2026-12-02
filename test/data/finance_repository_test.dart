import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/core/constants/db_constants.dart';
import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';
import 'package:app_responsabilidad_financiera/data/repositories/budget_repository.dart';
import 'package:app_responsabilidad_financiera/data/repositories/finance_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'FinanceRepository calcula saldos por cuenta, períodos y préstamos',
    () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final repo = FinanceRepository(appDb);
      final db = await appDb.database;

      // Ingreso de Bs. 500 en Efectivo hoy
      final now = DateTime(2026, 12, 2, 10, 0); // Miércoles
      await repo.createTransaction(
        type: TransactionType.income,
        amount: 500,
        categoryId: '20000000-0000-4000-8000-000000000006', // Sueldo
        accountId: SeedData.efectivoAccountId,
        date: now,
      );

      // Gasto hoy en Efectivo (Bs. 20)
      final txToday = await repo.createTransaction(
        type: TransactionType.expense,
        amount: 20,
        categoryId: '20000000-0000-4000-8000-000000000001', // Transporte
        subcategoryId: '30000000-0000-4000-8000-000000000001', // Minibús
        accountId: SeedData.efectivoAccountId,
        note: 'Ida y vuelta',
        date: now,
      );

      // Gasto de esta semana (Lunes 2026-11-30) en Banco/QR (Bs. 50)
      await repo.createTransaction(
        type: TransactionType.expense,
        amount: 50,
        categoryId: '20000000-0000-4000-8000-000000000002', // Comida
        subcategoryId: '30000000-0000-4000-8000-000000000005', // Almuerzo
        accountId: SeedData.bancoQrAccountId,
        date: DateTime(2026, 11, 30, 13, 0),
      );

      // Préstamo desde Efectivo (Bs. 100) con abono en Banco / QR (Bs. 40)
      await db.insert(
        DbConstants.tableLoans,
        Loan(
          id: 'loan-1',
          personName: 'Ana',
          totalAmount: 100,
          paidAmount: 40,
          loanDate: now,
          status: LoanStatus.partial,
          accountId: SeedData.efectivoAccountId,
          updatedAt: now.toUtc(),
        ).toMap(),
      );
      await db.insert(
        DbConstants.tableLoanPayments,
        LoanPayment(
          id: 'pay-1',
          loanId: 'loan-1',
          amount: 40,
          paymentDate: now,
          accountId: SeedData.bancoQrAccountId,
          updatedAt: now.toUtc(),
        ).toMap(),
      );

      final snapshot = await repo.getDashboardSnapshot(now: now);

      // Efectivo: +500 -20 -100 = 380
      // Banco / QR: -50 +40 = -10
      // Total: 370
      final efectivo = snapshot.accountBalances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      final banco = snapshot.accountBalances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      expect(efectivo.balance, 380);
      expect(banco.balance, -10);
      expect(snapshot.totalBalance, 370);

      // Períodos para 2026-12-02 (miércoles):
      // Hoy: 20, Semana (desde lun 30 nov): 70, Mes (dic): 20, Año (2026): 70
      expect(snapshot.expenses.today, 20);
      expect(snapshot.expenses.week, 70);
      expect(snapshot.expenses.month, 20);
      expect(snapshot.expenses.year, 70);

      // Préstamos pendientes: 60 Bs. (1 persona)
      expect(snapshot.loanSummary.totalOwed, 60);
      expect(snapshot.loanSummary.personCount, 1);

      // Movimientos recientes
      expect(snapshot.recentTransactions.length, 3);
      expect(
        snapshot.recentTransactions.any(
          (t) =>
              t.transaction.id == txToday.id &&
              t.categoryName == 'Transporte' &&
              t.subcategoryName == 'Minibús',
        ),
        isTrue,
      );

      // Crear subcategoría al vuelo y soft delete de transacción
      final customSub = await repo.createSubcategory(
        categoryId: '20000000-0000-4000-8000-000000000001',
        name: 'PumaKatari',
      );
      expect(customSub.syncStatus, SyncStatus.pending);

      await repo.softDeleteTransaction(txToday.id);
      final afterDelete = await repo.getDashboardSnapshot(now: now);
      expect(afterDelete.expenses.today, 0);
      expect(afterDelete.recentTransactions.length, 2);

      await appDb.close();
    },
  );

  test('BudgetRepository guarda y lee límites diario y mensual', () async {
    final repo = BudgetRepository();
    expect((await repo.load()).hasAnyLimit, isFalse);

    final saved = await repo.save(dailyLimit: 50, monthlyLimit: 1500);
    expect(saved.dailyLimit, 50);
    expect(saved.monthlyLimit, 1500);

    final reloaded = await repo.load();
    expect(reloaded.dailyLimit, 50);
    expect(reloaded.monthlyLimit, 1500);
  });
}
