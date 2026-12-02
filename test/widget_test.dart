import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/core/widgets/app_logo.dart';
import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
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
      await tester.pump(const Duration(milliseconds: 300));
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

  testWidgets('Dashboard y Registro Rápido (<5s) registran gasto en SQLite', (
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

    await _pumpUntilFound(tester, find.text('Saldo disponible total'));

    // Verifica Dashboard inicial con AppLogo compacto en AppBar
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Responsabilidad Financiera'), findsNothing);
    expect(find.text('Solo local'), findsOneWidget);
    expect(find.text('Efectivo: '), findsOneWidget);
    expect(find.text('Banco / QR: '), findsOneWidget);
    expect(find.text('Me deben: Bs. 0.00 (0 personas)'), findsOneWidget);

    // Abre Registro Rápido desde el FAB +
    await tester.tap(find.byIcon(Icons.add));
    await _pumpUntilFound(tester, find.text('Transporte'));

    // Ingresa monto y selecciona Categoría -> Subcategoría
    await tester.enterText(find.byType(TextField).first, '12.50');
    await tester.ensureVisible(find.text('Transporte'));
    await tester.tap(find.text('Transporte'));
    await _pumpUntilFound(tester, find.text('Minibús'));

    expect(find.text('Minibús'), findsOneWidget);
    expect(find.text('Teleférico'), findsOneWidget);
    expect(find.text('+ Nueva'), findsOneWidget);

    await tester.ensureVisible(find.text('Minibús'));
    await tester.tap(find.text('Minibús'));
    await tester.pump(const Duration(milliseconds: 200));

    final saveBtn = find.text('Guardar Gasto');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _pumpUntilFound(tester, find.text('-Bs. 12.50'));

    // Verifica que el saldo y el movimiento reciente aparecen inmediatamente en el Dashboard
    expect(find.text('-Bs. 12.50'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Minibús'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Minibús'), findsOneWidget);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 350));
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(() async {
      await testSyncService.dispose();
      await testDb.close();
    });
  });
}
