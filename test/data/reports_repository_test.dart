import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';
import 'package:app_responsabilidad_financiera/data/repositories/finance_repository.dart';
import 'package:app_responsabilidad_financiera/data/repositories/reports_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'ReportsRepository calcula períodos, drill-down de subcategorías y gastos hormiga',
    () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final financeRepo = FinanceRepository(appDb);
      final reportsRepo = ReportsRepository(appDb);

      final anchor = DateTime(2026, 12, 10, 12, 0);

      // Ingreso de Bs. 1000 en diciembre
      await financeRepo.createTransaction(
        type: TransactionType.income,
        amount: 1000,
        categoryId: '20000000-0000-4000-8000-000000000006', // Sueldo
        accountId: SeedData.bancoQrAccountId,
        date: DateTime(2026, 12, 1, 9, 0),
      );

      // Gastos en Transporte (Bs. 60 = 40 Minibús + 20 Teleférico)
      await financeRepo.createTransaction(
        type: TransactionType.expense,
        amount: 40,
        categoryId: '20000000-0000-4000-8000-000000000001',
        subcategoryId: '30000000-0000-4000-8000-000000000001', // Minibús
        accountId: SeedData.efectivoAccountId,
        date: DateTime(2026, 12, 10, 8, 0),
      );
      await financeRepo.createTransaction(
        type: TransactionType.expense,
        amount: 20,
        categoryId: '20000000-0000-4000-8000-000000000001',
        subcategoryId: '30000000-0000-4000-8000-000000000002', // Teleférico
        accountId: SeedData.efectivoAccountId,
        date: DateTime(2026, 12, 10, 18, 0),
      );

      // Gastos Hormiga (Bs. 40 = 15 Coca-Cola + 25 Megas)
      await financeRepo.createTransaction(
        type: TransactionType.expense,
        amount: 15,
        categoryId: '20000000-0000-4000-8000-000000000004',
        subcategoryId: '30000000-0000-4000-8000-000000000011',
        accountId: SeedData.efectivoAccountId,
        date: DateTime(2026, 12, 9, 15, 0),
      );
      await financeRepo.createTransaction(
        type: TransactionType.expense,
        amount: 25,
        categoryId: '20000000-0000-4000-8000-000000000004',
        subcategoryId: '30000000-0000-4000-8000-000000000012',
        accountId: SeedData.bancoQrAccountId,
        date: DateTime(2026, 12, 8, 11, 0),
      );

      // Gasto en otro mes (noviembre) que NO debe entrar en diciembre
      await financeRepo.createTransaction(
        type: TransactionType.expense,
        amount: 500,
        categoryId: '20000000-0000-4000-8000-000000000002',
        subcategoryId: '30000000-0000-4000-8000-000000000005',
        accountId: SeedData.efectivoAccountId,
        date: DateTime(2026, 11, 20, 12, 0),
      );

      // 1. Reporte Mensual (diciembre)
      final monthReport = await reportsRepo.getPeriodReport(
        period: ReportPeriod.month,
        anchorDate: anchor,
      );
      expect(monthReport.totalIncome, 1000);
      expect(monthReport.totalExpense, 100);
      expect(monthReport.netBalance, 900);
      expect(monthReport.antExpenseTotal, 40);
      expect(monthReport.antExpensePercentage, closeTo(40.0, 0.01));
      expect(monthReport.antExpenseCount, 2);

      // Ranking: Transporte (60%) primero, Gastos Hormiga (40%) segundo
      expect(monthReport.categoryBreakdown, hasLength(2));
      final transport = monthReport.categoryBreakdown.first;
      expect(transport.categoryName, 'Transporte');
      expect(transport.totalAmount, 60);
      expect(transport.percentage, closeTo(60.0, 0.01));

      // Drill-down de subcategorías en Transporte
      expect(transport.subcategories, hasLength(2));
      expect(transport.subcategories[0].name, 'Minibús');
      expect(transport.subcategories[0].totalAmount, 40);
      expect(
        transport.subcategories[0].percentageOfCategory,
        closeTo(66.67, 0.1),
      );
      expect(transport.subcategories[1].name, 'Teleférico');
      expect(transport.subcategories[1].totalAmount, 20);

      // 2. Reporte Diario (10 dic): solo Transporte Bs. 60
      final dayReport = await reportsRepo.getPeriodReport(
        period: ReportPeriod.day,
        anchorDate: anchor,
      );
      expect(dayReport.totalExpense, 60);
      expect(dayReport.antExpenseTotal, 0);

      // 3. Reporte Anual (2026): incluye noviembre (500) + diciembre (100) = 600
      final yearReport = await reportsRepo.getPeriodReport(
        period: ReportPeriod.year,
        anchorDate: anchor,
      );
      expect(yearReport.totalExpense, 600);
      expect(yearReport.totalIncome, 1000);
      expect(yearReport.netBalance, 400);

      // 4. Navegación hacia atrás (mes anterior: noviembre)
      final prevMonthAnchor = ReportsRepository.shiftAnchor(
        ReportPeriod.month,
        anchor,
        -1,
      );
      final novReport = await reportsRepo.getPeriodReport(
        period: ReportPeriod.month,
        anchorDate: prevMonthAnchor,
      );
      expect(novReport.totalExpense, 500);
      expect(novReport.totalIncome, 0);

      await appDb.close();
    },
  );

  test(
    'FinanceRepository CRUD de categorías, subcategorías y saldo inicial',
    () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final repo = FinanceRepository(appDb);

      // Crear, editar y eliminar categoría con subcategoría
      final cat = await repo.createCategory(
        name: 'Mascotas',
        type: TransactionType.expense,
        iconName: 'shopping_bag',
        colorHex: '#4F46E5',
        isAntExpense: false,
      );
      final sub = await repo.createSubcategory(
        categoryId: cat.id,
        name: 'Croquetas',
      );

      await repo.updateCategory(
        id: cat.id,
        name: 'Veterinaria y Mascotas',
        type: TransactionType.expense,
        iconName: 'medical_services',
        colorHex: '#0D9488',
        isAntExpense: false,
      );
      await repo.updateSubcategory(
        id: sub.id,
        name: 'Comida perro',
        isAntExpense: true,
      );

      final cats = await repo.getCategories();
      final updatedCat = cats.firstWhere((c) => c.id == cat.id);
      expect(updatedCat.name, 'Veterinaria y Mascotas');

      final subs = await repo.getSubcategories(categoryId: cat.id);
      expect(subs.single.name, 'Comida perro');
      expect(subs.single.isAntExpense, isTrue);

      await repo.softDeleteCategory(cat.id);
      expect(
        (await repo.getCategories()).any((c) => c.id == cat.id),
        isFalse,
      );
      expect(
        (await repo.getSubcategories(categoryId: cat.id)),
        isEmpty,
      );

      // Editar saldo inicial de Efectivo
      await repo.updateAccountInitialBalance(
        accountId: SeedData.efectivoAccountId,
        initialBalance: 250.5,
      );
      final balances = await repo.getAccountBalances();
      final efectivo = balances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );
      expect(efectivo.balance, 250.5);

      await appDb.close();
    },
  );
}
