import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';
import 'package:app_responsabilidad_financiera/data/repositories/finance_repository.dart';
import 'package:app_responsabilidad_financiera/data/repositories/reports_repository.dart';
import 'package:app_responsabilidad_financiera/data/sync/sync_service.dart';
import 'package:app_responsabilidad_financiera/main.dart';

class _OfflineFakeConnectivity implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.none,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 200));
      return;
    }
  }
  fail('Timed out waiting for $finder');
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Transferencia de Bs. 20 de Banco/QR a Efectivo actualiza saldos, mantiene total y no altera reportes',
    () async {
      final appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final financeRepo = FinanceRepository(appDb);
      final reportsRepo = ReportsRepository(appDb);
      final now = DateTime.now();

      // Saldos iniciales reales: Banco / QR = 100, Efectivo = 50 -> Total = 150
      await financeRepo.updateAccountInitialBalance(
        accountId: SeedData.bancoQrAccountId,
        initialBalance: 100,
      );
      await financeRepo.updateAccountInitialBalance(
        accountId: SeedData.efectivoAccountId,
        initialBalance: 50,
      );

      // Validaciones de negocio
      await expectLater(
        () => financeRepo.createTransfer(
          fromAccountId: SeedData.bancoQrAccountId,
          toAccountId: SeedData.bancoQrAccountId,
          amount: 20,
        ),
        throwsArgumentError,
      );
      await expectLater(
        () => financeRepo.createTransfer(
          fromAccountId: SeedData.bancoQrAccountId,
          toAccountId: SeedData.efectivoAccountId,
          amount: 0,
        ),
        throwsArgumentError,
      );

      // Ejecutar transferencia de Bs. 20: Banco / QR -> Efectivo
      final created = await financeRepo.createTransfer(
        fromAccountId: SeedData.bancoQrAccountId,
        toAccountId: SeedData.efectivoAccountId,
        amount: 20,
        note: 'Cambio con compañero',
        date: now,
      );
      expect(created.syncStatus, SyncStatus.pending);

      final snapshot = await financeRepo.getDashboardSnapshot(now: now);
      final banco = snapshot.accountBalances.firstWhere(
        (b) => b.account.id == SeedData.bancoQrAccountId,
      );
      final efectivo = snapshot.accountBalances.firstWhere(
        (b) => b.account.id == SeedData.efectivoAccountId,
      );

      expect(banco.balance, 80);
      expect(efectivo.balance, 70);
      expect(snapshot.totalBalance, 150);

      // No se cuenta como gasto ni ingreso en Dashboard ni Reportes
      expect(snapshot.expenses.today, 0);
      expect(snapshot.expenses.week, 0);
      expect(snapshot.expenses.month, 0);
      expect(snapshot.expenses.year, 0);

      final report = await reportsRepo.getPeriodReport(
        period: ReportPeriod.month,
        anchorDate: now,
      );
      expect(report.totalIncome, 0);
      expect(report.totalExpense, 0);
      expect(report.netBalance, 0);
      expect(report.antExpenseTotal, 0);

      // Aparece en transferencias recientes
      expect(snapshot.recentTransfers, hasLength(1));
      expect(snapshot.recentTransfers.first.fromAccountName, 'Banco / QR');
      expect(snapshot.recentTransfers.first.toAccountName, 'Efectivo');

      // Soft delete restaura ambos saldos
      await financeRepo.softDeleteTransfer(created.id);
      final afterDelete = await financeRepo.getDashboardSnapshot(now: now);
      expect(
        afterDelete.accountBalances
            .firstWhere((b) => b.account.id == SeedData.bancoQrAccountId)
            .balance,
        100,
      );
      expect(
        afterDelete.accountBalances
            .firstWhere((b) => b.account.id == SeedData.efectivoAccountId)
            .balance,
        50,
      );
      expect(afterDelete.recentTransfers, isEmpty);

      await appDb.close();
    },
  );

  testWidgets('Dashboard permite registrar cambio entre cuentas y lo muestra neutro', (
    WidgetTester tester,
  ) async {
    late AppDatabase testDb;
    late SyncService testSyncService;

    await tester.runAsync(() async {
      testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      await testDb.database;
      testSyncService = SyncService(
        database: testDb,
        connectivity: _OfflineFakeConnectivity(),
        isRemoteConfigured: () => false,
      );
      await testSyncService.initialize();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          syncServiceProvider.overrideWithValue(testSyncService),
        ],
        child: const AppResponsabilidadFinanciera(skipSplash: true),
      ),
    );

    await _pumpUntilFound(tester, find.text('Cambiar'));
    await tester.tap(find.text('Cambiar'));
    await _pumpUntilFound(tester, find.byKey(const Key('transfer_amount_field')));

    await tester.enterText(
      find.byKey(const Key('transfer_amount_field')),
      '20',
    );
    await tester.ensureVisible(find.text('Guardar cambio'));
    await tester.tap(find.text('Guardar cambio'));

    await _pumpUntilFound(tester, find.text('-Bs. 20.00'));
    await tester.scrollUntilVisible(
      find.text('Banco / QR → Efectivo'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Banco / QR → Efectivo'), findsOneWidget);
    expect(find.text('Cambio'), findsOneWidget);
    expect(find.text('Bs. 20.00'), findsWidgets);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(() async {
      await testSyncService.dispose();
      await testDb.close();
    });
  });
}
