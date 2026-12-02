import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';
import 'package:app_responsabilidad_financiera/data/repositories/finance_repository.dart';
import 'package:app_responsabilidad_financiera/data/repositories/loan_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'LoanRepository maneja ciclo pending -> partial -> paid y actualiza saldos de cuentas',
    () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final financeRepo = FinanceRepository(appDb);
      final loanRepo = LoanRepository(appDb);

      // Saldo inicial en Efectivo = Bs. 300
      await financeRepo.createTransaction(
        type: TransactionType.income,
        amount: 300,
        categoryId: '20000000-0000-4000-8000-000000000006',
        accountId: SeedData.efectivoAccountId,
      );

      // 1. Crear préstamo de Bs. 120 desde Efectivo (estado: pending)
      final created = await loanRepo.createLoan(
        personName: 'Carlos',
        totalAmount: 120,
        accountId: SeedData.efectivoAccountId,
        reason: 'Entradas cine',
        loanDate: DateTime(2026, 12, 1),
        dueDate: DateTime(2026, 12, 10),
      );

      expect(created.status, LoanStatus.pending);
      expect(created.paidAmount, 0);
      expect(created.remainingAmount, 120);
      expect(created.syncStatus, SyncStatus.pending);

      var balances = await financeRepo.getAccountBalances();
      var efectivo = balances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      var banco = balances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      expect(efectivo.balance, 180); // 300 - 120
      expect(banco.balance, 0);

      // 2. Registrar abono parcial de Bs. 45 en Banco / QR (estado: partial)
      final partial = await loanRepo.registerPayment(
        loanId: created.id,
        amount: 45,
        accountId: SeedData.bancoQrAccountId,
        paymentDate: DateTime(2026, 12, 2),
      );

      expect(partial.status, LoanStatus.partial);
      expect(partial.paidAmount, 45);
      expect(partial.remainingAmount, 75);

      balances = await financeRepo.getAccountBalances();
      efectivo = balances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      banco = balances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      expect(efectivo.balance, 180);
      expect(banco.balance, 45);

      // 3. Rechazar abono mayor al saldo pendiente
      await expectLater(
        () => loanRepo.registerPayment(
          loanId: created.id,
          amount: 80,
          accountId: SeedData.efectivoAccountId,
        ),
        throwsArgumentError,
      );

      // 4. Registrar pago total restante de Bs. 75 en Efectivo (estado: paid)
      final paid = await loanRepo.registerPayment(
        loanId: created.id,
        amount: 75,
        accountId: SeedData.efectivoAccountId,
        paymentDate: DateTime(2026, 12, 3),
      );

      expect(paid.status, LoanStatus.paid);
      expect(paid.paidAmount, 120);
      expect(paid.remainingAmount, 0);

      final loansWithPayments = await loanRepo.getLoansWithPayments();
      expect(loansWithPayments, hasLength(1));
      expect(loansWithPayments.first.payments, hasLength(2));

      balances = await financeRepo.getAccountBalances();
      efectivo = balances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      banco = balances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      expect(efectivo.balance, 255); // 180 + 75
      expect(banco.balance, 45);

      final summary = await financeRepo.getLoanSummary();
      expect(summary.totalOwed, 0);
      expect(summary.personCount, 0);

      // 5. Eliminar préstamo lógicamente restaura saldos
      await loanRepo.softDeleteLoan(created.id);
      expect(await loanRepo.getLoansWithPayments(), isEmpty);

      balances = await financeRepo.getAccountBalances();
      efectivo = balances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      banco = balances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      expect(efectivo.balance, 300);
      expect(banco.balance, 0);

      await appDb.close();
    },
  );
}
