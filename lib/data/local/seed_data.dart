import 'package:sqflite/sqflite.dart';

import '../../core/constants/db_constants.dart';
import '../models/models.dart';

/// Datos semilla precargados al inicializar la base de datos por primera vez.
/// Los UUIDs coinciden exactamente con `supabase/schema.sql` para evitar
/// duplicados al activar la sincronización con Supabase.
abstract final class SeedData {
  static final DateTime _seedTimestamp = DateTime.utc(2026, 1, 1);

  static const String efectivoAccountId =
      '10000000-0000-4000-8000-000000000001';
  static const String bancoQrAccountId =
      '10000000-0000-4000-8000-000000000002';

  static List<Account> get accounts => [
    Account(
      id: efectivoAccountId,
      name: 'Efectivo',
      initialBalance: 0,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Account(
      id: bancoQrAccountId,
      name: 'Banco / QR',
      initialBalance: 0,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
  ];

  static List<Category> get categories => [
    // Gastos
    Category(
      id: '20000000-0000-4000-8000-000000000001',
      name: 'Transporte',
      type: TransactionType.expense,
      iconName: 'directions_bus',
      colorHex: '#2563EB',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000002',
      name: 'Comida',
      type: TransactionType.expense,
      iconName: 'restaurant',
      colorHex: '#EA580C',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000003',
      name: 'Entretenimiento',
      type: TransactionType.expense,
      iconName: 'celebration',
      colorHex: '#9333EA',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000004',
      name: 'Gastos Hormiga',
      type: TransactionType.expense,
      iconName: 'bug_report',
      colorHex: '#E11D48',
      isAntExpense: true,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000005',
      name: 'Otros Gastos',
      type: TransactionType.expense,
      iconName: 'receipt_long',
      colorHex: '#64748B',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    // Ingresos
    Category(
      id: '20000000-0000-4000-8000-000000000006',
      name: 'Sueldo',
      type: TransactionType.income,
      iconName: 'payments',
      colorHex: '#16A34A',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000007',
      name: 'Beca UMSA',
      type: TransactionType.income,
      iconName: 'school',
      colorHex: '#0D9488',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000008',
      name: 'Proyectos Web / Ventas',
      type: TransactionType.income,
      iconName: 'laptop_mac',
      colorHex: '#0284C7',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Category(
      id: '20000000-0000-4000-8000-000000000009',
      name: 'Otros Ingresos',
      type: TransactionType.income,
      iconName: 'savings',
      colorHex: '#65A30D',
      isAntExpense: false,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
  ];

  static List<Subcategory> get subcategories => [
    // Transporte
    Subcategory(
      id: '30000000-0000-4000-8000-000000000001',
      categoryId: '20000000-0000-4000-8000-000000000001',
      name: 'Minibús',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000002',
      categoryId: '20000000-0000-4000-8000-000000000001',
      name: 'Teleférico',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000003',
      categoryId: '20000000-0000-4000-8000-000000000001',
      name: 'Taxi',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000004',
      categoryId: '20000000-0000-4000-8000-000000000001',
      name: 'Trufi / Moto',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    // Comida
    Subcategory(
      id: '30000000-0000-4000-8000-000000000005',
      categoryId: '20000000-0000-4000-8000-000000000002',
      name: 'Almuerzo',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000006',
      categoryId: '20000000-0000-4000-8000-000000000002',
      name: 'Desayuno / Cena',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000007',
      categoryId: '20000000-0000-4000-8000-000000000002',
      name: 'Compra de producto',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    // Entretenimiento
    Subcategory(
      id: '30000000-0000-4000-8000-000000000008',
      categoryId: '20000000-0000-4000-8000-000000000003',
      name: 'Cenas con alguien',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000009',
      categoryId: '20000000-0000-4000-8000-000000000003',
      name: 'Fiestas / Salidas',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000010',
      categoryId: '20000000-0000-4000-8000-000000000003',
      name: 'Cine / Otros',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    // Gastos Hormiga
    Subcategory(
      id: '30000000-0000-4000-8000-000000000011',
      categoryId: '20000000-0000-4000-8000-000000000004',
      name: 'Coca-Cola / Sodas',
      isAntExpense: true,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000012',
      categoryId: '20000000-0000-4000-8000-000000000004',
      name: 'Megas / Saldo',
      isAntExpense: true,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000013',
      categoryId: '20000000-0000-4000-8000-000000000004',
      name: 'Snacks / Dulces',
      isAntExpense: true,
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    // Otros Gastos
    Subcategory(
      id: '30000000-0000-4000-8000-000000000014',
      categoryId: '20000000-0000-4000-8000-000000000005',
      name: 'Servicios',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000015',
      categoryId: '20000000-0000-4000-8000-000000000005',
      name: 'Universidad',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
    Subcategory(
      id: '30000000-0000-4000-8000-000000000016',
      categoryId: '20000000-0000-4000-8000-000000000005',
      name: 'Varios',
      syncStatus: SyncStatus.synced,
      updatedAt: _seedTimestamp,
    ),
  ];

  /// Inserta de forma idempotente todas las cuentas, categorías y subcategorías semilla.
  static Future<void> seed(DatabaseExecutor db) async {
    final batch = db.batch();

    for (final account in accounts) {
      batch.insert(
        DbConstants.tableAccounts,
        account.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    for (final category in categories) {
      batch.insert(
        DbConstants.tableCategories,
        category.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    for (final subcategory in subcategories) {
      batch.insert(
        DbConstants.tableSubcategories,
        subcategory.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await batch.commit(noResult: true);
  }
}
