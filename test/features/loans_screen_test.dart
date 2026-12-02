import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/repositories/loan_repository.dart';
import 'package:app_responsabilidad_financiera/data/sync/sync_service.dart';
import 'package:app_responsabilidad_financiera/features/loans/loans_screen.dart';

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

  testWidgets('LoansScreen muestra vencidos en rojo y permite pago total', (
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
      await LoanRepository(testDb).createLoan(
        personName: 'Lucía',
        totalAmount: 100,
        accountId: SeedData.efectivoAccountId,
        reason: 'Libro',
        loanDate: DateTime(2026, 11, 1),
        dueDate: DateTime(2026, 11, 15), // Vencido respecto a 2026-12-01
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
        child: const MaterialApp(home: LoansScreen()),
      ),
    );

    await _pumpUntilFound(tester, find.text('Lucía'));

    expect(find.text('Pendientes (1)'), findsOneWidget);
    expect(find.text('Pagados (0)'), findsOneWidget);
    expect(find.textContaining('Vencido:'), findsOneWidget);

    // Registra pago total desde el botón rápido
    await tester.tap(find.text('Registrar pago'));
    await _pumpUntilFound(tester, find.text('Pago total (Bs. 100.00)'));

    await tester.tap(find.text('Pago total (Bs. 100.00)'));
    await tester.pump();
    await tester.ensureVisible(find.text('Confirmar pago'));
    await tester.tap(find.text('Confirmar pago'));

    await _pumpUntilFound(tester, find.text('Pagados (1)'));
    expect(find.text('Pendientes (0)'), findsOneWidget);

    await tester.tap(find.text('Pagados (1)'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Lucía'), findsOneWidget);
    expect(find.text('Pagado'), findsWidgets);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await testSyncService.dispose();
      await testDb.close();
    });
    await tester.pump();
  });
}
