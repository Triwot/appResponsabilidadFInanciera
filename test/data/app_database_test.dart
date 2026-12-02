import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/core/constants/db_constants.dart';
import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  test('AppDatabase inicializa tablas y datos semilla requeridos', () async {
    final dbProvider = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );

    final db = await dbProvider.database;
    final accounts = await dbProvider.getActiveAccounts();
    final categories = await dbProvider.getActiveCategories();
    final subcategories = await dbProvider.getActiveSubcategories();

    expect(accounts.map((a) => a.name).toList(), ['Banco / QR', 'Efectivo']);
    expect(categories.length, 9);
    expect(
      categories.where((c) => c.type == TransactionType.expense).length,
      5,
    );
    expect(
      categories.where((c) => c.type == TransactionType.income).length,
      4,
    );
    expect(subcategories.length, 16);

    final antCategory = categories.firstWhere((c) => c.name == 'Gastos Hormiga');
    expect(antCategory.isAntExpense, isTrue);

    final antSubcategories = await dbProvider.getActiveSubcategories(
      categoryId: antCategory.id,
    );
    expect(antSubcategories.map((s) => s.name).toSet(), {
      'Coca-Cola / Sodas',
      'Megas / Saldo',
      'Snacks / Dulces',
    });
    expect(antSubcategories.every((s) => s.isAntExpense), isTrue);

    // Verifica que todas las tablas existen y tienen foreign keys activas.
    final fkResult = await db.rawQuery('PRAGMA foreign_keys');
    expect(fkResult.first['foreign_keys'], 1);

    for (final table in DbConstants.syncTableOrder) {
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        [table],
      );
      expect(rows, hasLength(1));
    }

    expect(await dbProvider.countPendingChanges(), 0);
    await dbProvider.close();
  });
}
