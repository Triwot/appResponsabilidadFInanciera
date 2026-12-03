import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:app_responsabilidad_financiera/core/constants/db_constants.dart';
import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/local/seed_data.dart';
import 'package:app_responsabilidad_financiera/data/models/models.dart';
import 'package:app_responsabilidad_financiera/data/sync/sync_service.dart';

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity({required this.results});

  final List<ConnectivityResult> results;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => results;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

class _FakeRemoteAdapter implements RemoteSyncAdapter {
  final Map<String, Map<String, Map<String, dynamic>>> tables = {
    for (final table in DbConstants.syncTableOrder) table: {},
  };

  @override
  Future<void> upsertRows(
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    final store = tables[table]!;
    for (final row in rows) {
      store[row['id'] as String] = Map<String, dynamic>.from(row);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchUpdatedSince(
    String table,
    DateTime? since,
  ) async {
    final rows = tables[table]!.values;
    if (since == null) return rows.toList();
    return rows.where((row) {
      final updatedAt = DateTime.parse(row['updated_at'] as String).toUtc();
      return updatedAt.isAfter(since.toUtc());
    }).toList();
  }
}

void main() {
  const uuid = Uuid();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SyncService funciona seguro en modo Solo Local sin Supabase', () async {
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final syncService = SyncService(
      database: db,
      connectivity: _FakeConnectivity(results: [ConnectivityResult.wifi]),
      isRemoteConfigured: () => false,
    );

    await syncService.initialize();
    final synced = await syncService.syncNow();

    expect(synced, isFalse);
    expect(syncService.currentState.isConfigured, isFalse);
    expect(syncService.currentState.lastError, isNull);

    await syncService.dispose();
    await db.close();
  });

  test('SyncService sube pendientes y descarga cambios remotos con LWW', () async {
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final remote = _FakeRemoteAdapter();
    final syncService = SyncService(
      database: db,
      remoteAdapter: remote,
      connectivity: _FakeConnectivity(results: [ConnectivityResult.wifi]),
      isRemoteConfigured: () => true,
      currentUserIdProvider: () => 'user-test-123',
    );

    final sqlite = await db.database;
    final txId = uuid.v4();
    final localTx = TransactionModel(
      id: txId,
      type: TransactionType.expense,
      amount: 3.50,
      categoryId: '20000000-0000-4000-8000-000000000001',
      subcategoryId: '30000000-0000-4000-8000-000000000001',
      accountId: SeedData.efectivoAccountId,
      note: 'Pasaje minibús',
      date: DateTime.utc(2026, 12, 1, 10),
      syncStatus: SyncStatus.pending,
      updatedAt: DateTime.utc(2026, 12, 1, 10),
    );
    await sqlite.insert(DbConstants.tableTransactions, localTx.toMap());

    // Simula un préstamo creado en otro dispositivo en Supabase.
    final remoteLoanId = uuid.v4();
    final remoteLoan = Loan(
      id: remoteLoanId,
      personName: 'Carlos',
      totalAmount: 150,
      paidAmount: 50,
      reason: 'Almuerzo',
      loanDate: DateTime.utc(2026, 12, 1, 9),
      status: LoanStatus.partial,
      accountId: SeedData.bancoQrAccountId,
      syncStatus: SyncStatus.synced,
      updatedAt: DateTime.utc(2026, 12, 1, 11),
    );
    await remote.upsertRows(
      DbConstants.tableLoans,
      [remoteLoan.toMap(forSupabase: true)],
    );

    await syncService.initialize();
    final ok = await syncService.syncNow();

    expect(ok, isTrue);
    expect(syncService.currentState.pendingCount, 0);
    final pushedTx = remote.tables[DbConstants.tableTransactions]![txId];
    expect(pushedTx, isNotNull);
    expect(pushedTx!['user_id'], 'user-test-123');

    final localRows = await sqlite.query(
      DbConstants.tableTransactions,
      where: 'id = ?',
      whereArgs: [txId],
    );
    expect(localRows.first['sync_status'], DbConstants.syncSynced);

    final pulledLoanRows = await sqlite.query(
      DbConstants.tableLoans,
      where: 'id = ?',
      whereArgs: [remoteLoanId],
    );
    expect(pulledLoanRows, hasLength(1));
    expect(pulledLoanRows.first['person_name'], 'Carlos');

    await syncService.dispose();
    await db.close();
  });

  test('SyncService no sincroniza si currentUser es null y clearAllUserData limpia las 7 tablas', () async {
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final remote = _FakeRemoteAdapter();
    final syncService = SyncService(
      database: db,
      remoteAdapter: remote,
      connectivity: _FakeConnectivity(results: [ConnectivityResult.wifi]),
      isRemoteConfigured: () => true,
      currentUserIdProvider: () => null,
    );

    await syncService.initialize();
    final synced = await syncService.syncNow();
    expect(synced, isFalse);

    expect(await db.getActiveAccounts(), isNotEmpty);
    await db.clearAllUserData();
    expect(await db.getActiveAccounts(), isEmpty);
    expect(await db.getActiveCategories(), isEmpty);

    await syncService.dispose();
    await db.close();
  });
}
