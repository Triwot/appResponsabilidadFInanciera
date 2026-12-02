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
import 'package:app_responsabilidad_financiera/data/sync/sync_service.dart';
import 'package:app_responsabilidad_financiera/features/reports/reports_screen.dart';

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
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ReportsScreen muestra gastos hormiga y drill-down de categoría', (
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
      final repo = FinanceRepository(testDb);
      final now = DateTime.now();

      await repo.createTransaction(
        type: TransactionType.expense,
        amount: 30,
        categoryId: '20000000-0000-4000-8000-000000000001',
        subcategoryId: '30000000-0000-4000-8000-000000000001', // Minibús
        accountId: SeedData.efectivoAccountId,
        date: now,
      );
      await repo.createTransaction(
        type: TransactionType.expense,
        amount: 10,
        categoryId: '20000000-0000-4000-8000-000000000004', // Gastos Hormiga
        subcategoryId: '30000000-0000-4000-8000-000000000011',
        accountId: SeedData.efectivoAccountId,
        date: now,
      );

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
        child: const MaterialApp(home: ReportsScreen()),
      ),
    );

    await _pumpUntilFound(tester, find.text('Transporte'));

    expect(find.text('Detector de Gastos Hormiga'), findsOneWidget);
    expect(find.text('Bs. 10.00'), findsWidgets);

    // Toca Transporte para abrir el drill-down por subcategorías
    await tester.scrollUntilVisible(
      find.text('Transporte'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Transporte'));
    await tester.pump();
    await tester.tap(find.text('Transporte'));
    await _pumpUntilFound(tester, find.text('Desglose por subcategoría'));

    expect(find.text('Minibús'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await testSyncService.dispose();
      await testDb.close();
    });
  });
}
