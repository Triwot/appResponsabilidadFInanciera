import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/config/env_config.dart';
import '../../core/constants/db_constants.dart';
import '../models/models.dart';
import 'seed_data.dart';

/// Proveedor central de SQLite (`sqflite`) para operación Offline-First.
class AppDatabase {
  AppDatabase({
    this._databaseFactory,
    this._customPath,
    this._seedLocalDefaults,
  });

  static final AppDatabase instance = AppDatabase();

  final DatabaseFactory? _databaseFactory;
  final String? _customPath;
  final bool? _seedLocalDefaults;

  Database? _database;
  Future<Database>? _openingDatabase;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;

    final inFlight = _openingDatabase;
    if (inFlight != null) return inFlight;

    final opening = _openDatabase();
    _openingDatabase = opening;
    try {
      _database = await opening;
      return _database!;
    } finally {
      _openingDatabase = null;
    }
  }

  Future<Database> _openDatabase() async {
    final factory = _databaseFactory ?? databaseFactory;
    final path =
        _customPath ??
        p.join(await factory.getDatabasesPath(), DbConstants.databaseName);

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: DbConstants.databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  /// Migraciones incrementales sin pérdida de datos existentes.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createTransfersTable(db);
    }
  }

  Future<void> _createTransfersTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableTransfers} (
        id TEXT PRIMARY KEY,
        from_account_id TEXT NOT NULL,
        to_account_id TEXT NOT NULL,
        amount REAL NOT NULL,
        note TEXT,
        date TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transfers_date ON ${DbConstants.tableTransfers}(date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transfers_from ON ${DbConstants.tableTransfers}(from_account_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transfers_to ON ${DbConstants.tableTransfers}(to_account_id)',
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableAccounts} (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        initial_balance REAL NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableCategories} (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon_name TEXT NOT NULL,
        color_hex TEXT NOT NULL,
        is_ant_expense INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableSubcategories} (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        name TEXT NOT NULL,
        is_ant_expense INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES ${DbConstants.tableCategories}(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableTransactions} (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        subcategory_id TEXT NULL,
        account_id TEXT NOT NULL,
        note TEXT NULL,
        date TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES ${DbConstants.tableCategories}(id),
        FOREIGN KEY (subcategory_id) REFERENCES ${DbConstants.tableSubcategories}(id) ON DELETE SET NULL,
        FOREIGN KEY (account_id) REFERENCES ${DbConstants.tableAccounts}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableLoans} (
        id TEXT PRIMARY KEY,
        person_name TEXT NOT NULL,
        total_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        reason TEXT NULL,
        loan_date TEXT NOT NULL,
        due_date TEXT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        account_id TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES ${DbConstants.tableAccounts}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DbConstants.tableLoanPayments} (
        id TEXT PRIMARY KEY,
        loan_id TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_date TEXT NOT NULL,
        account_id TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT '${DbConstants.syncPending}',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (loan_id) REFERENCES ${DbConstants.tableLoans}(id) ON DELETE CASCADE,
        FOREIGN KEY (account_id) REFERENCES ${DbConstants.tableAccounts}(id)
      )
    ''');

    // Índices para consultas rápidas de dashboard, reportes y sincronización
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_subcategories_cat ON ${DbConstants.tableSubcategories}(category_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_date ON ${DbConstants.tableTransactions}(date DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_cat ON ${DbConstants.tableTransactions}(category_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_acc ON ${DbConstants.tableTransactions}(account_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_loans_status ON ${DbConstants.tableLoans}(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_loan_payments_loan ON ${DbConstants.tableLoanPayments}(loan_id)',
    );

    await _createTransfersTable(db);

    // En modo autenticado con Supabase, los datos iniciales los crea el trigger
    // handle_new_user en el servidor; solo sembramos localmente en modo Solo Local/tests.
    final shouldSeed = _seedLocalDefaults ?? !EnvConfig.hasCredentials;
    if (shouldSeed) {
      await SeedData.seed(db);
    }
  }

  // ---------------------------------------------------------------------------
  // Operaciones genéricas de soporte para SyncService y consultas rápidas
  // ---------------------------------------------------------------------------

  /// Devuelve filas pendientes de subir (`pending`, o `deleted` posteriores a [sinceDeletedIso]).
  Future<List<Map<String, dynamic>>> getRecordsToPush(
    String table, {
    String? sinceDeletedIso,
  }) async {
    final db = await database;
    if (sinceDeletedIso == null) {
      return db.query(
        table,
        where: '${DbConstants.colSyncStatus} IN (?, ?)',
        whereArgs: [DbConstants.syncPending, DbConstants.syncDeleted],
        orderBy: '${DbConstants.colUpdatedAt} ASC',
      );
    }

    return db.query(
      table,
      where:
          '${DbConstants.colSyncStatus} = ? OR (${DbConstants.colSyncStatus} = ? AND ${DbConstants.colUpdatedAt} > ?)',
      whereArgs: [
        DbConstants.syncPending,
        DbConstants.syncDeleted,
        sinceDeletedIso,
      ],
      orderBy: '${DbConstants.colUpdatedAt} ASC',
    );
  }

  /// Marca como `synced` los registros cuyo estado actual sea `pending`.
  Future<void> markPendingAsSynced(String table, List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE $table SET ${DbConstants.colSyncStatus} = ? '
      'WHERE ${DbConstants.colId} IN ($placeholders) AND ${DbConstants.colSyncStatus} = ?',
      [DbConstants.syncSynced, ...ids, DbConstants.syncPending],
    );
  }

  /// Cuenta registros pendientes locales en todas las tablas sincronizables.
  Future<int> countPendingChanges() async {
    final db = await database;
    final subqueries = DbConstants.syncTableOrder
        .map(
          (table) =>
              '(SELECT COUNT(*) FROM $table WHERE ${DbConstants.colSyncStatus} = ?)',
        )
        .join(' + ');
    final args = List<String>.filled(
      DbConstants.syncTableOrder.length,
      DbConstants.syncPending,
    );
    final result = await db.rawQuery('SELECT ($subqueries) AS cnt', args);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Aplica registros remotos usando resolución Last-Write-Wins por `updated_at`.
  Future<void> upsertRemoteBatch(
    String table,
    List<Map<String, dynamic>> remoteRows,
  ) async {
    if (remoteRows.isEmpty) return;
    final db = await database;

    await db.transaction((txn) async {
      for (final remoteRow in remoteRows) {
        final normalized = _normalizeRemoteRowForSqlite(table, remoteRow);
        final id = normalized[DbConstants.colId] as String;
        final existing = await txn.query(
          table,
          columns: [DbConstants.colUpdatedAt],
          where: '${DbConstants.colId} = ?',
          whereArgs: [id],
          limit: 1,
        );

        if (existing.isEmpty) {
          await txn.insert(
            table,
            normalized,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          continue;
        }

        final localUpdatedAt = ModelCodec.parseDateTime(
          existing.first[DbConstants.colUpdatedAt],
        );
        final remoteUpdatedAt = ModelCodec.parseDateTime(
          normalized[DbConstants.colUpdatedAt],
        );
        if (remoteUpdatedAt.isAfter(localUpdatedAt)) {
          await txn.update(
            table,
            normalized,
            where: '${DbConstants.colId} = ?',
            whereArgs: [id],
          );
        }
      }
    });
  }

  /// Normaliza tipos de Supabase (booleanos nativos / timestamptz) al formato SQLite.
  Map<String, dynamic> _normalizeRemoteRowForSqlite(
    String table,
    Map<String, dynamic> row,
  ) {
    return switch (table) {
      DbConstants.tableAccounts => Account.fromMap(row).toMap(),
      DbConstants.tableCategories => Category.fromMap(row).toMap(),
      DbConstants.tableSubcategories => Subcategory.fromMap(row).toMap(),
      DbConstants.tableTransactions => TransactionModel.fromMap(row).toMap(),
      DbConstants.tableLoans => Loan.fromMap(row).toMap(),
      DbConstants.tableLoanPayments => LoanPayment.fromMap(row).toMap(),
      DbConstants.tableTransfers => Transfer.fromMap(row).toMap(),
      _ => Map<String, dynamic>.from(row),
    };
  }

  Future<List<Account>> getActiveAccounts() async {
    final db = await database;
    final rows = await db.query(
      DbConstants.tableAccounts,
      where: '${DbConstants.colSyncStatus} != ?',
      whereArgs: [DbConstants.syncDeleted],
      orderBy: 'name ASC',
    );
    return rows.map(Account.fromMap).toList();
  }

  Future<List<Category>> getActiveCategories({TransactionType? type}) async {
    final db = await database;
    final where = type == null
        ? '${DbConstants.colSyncStatus} != ?'
        : '${DbConstants.colSyncStatus} != ? AND type = ?';
    final whereArgs = type == null
        ? [DbConstants.syncDeleted]
        : [DbConstants.syncDeleted, type.value];

    final rows = await db.query(
      DbConstants.tableCategories,
      where: where,
      whereArgs: whereArgs,
      orderBy: 'name ASC',
    );
    return rows.map(Category.fromMap).toList();
  }

  Future<List<Subcategory>> getActiveSubcategories({String? categoryId}) async {
    final db = await database;
    final where = categoryId == null
        ? '${DbConstants.colSyncStatus} != ?'
        : '${DbConstants.colSyncStatus} != ? AND category_id = ?';
    final whereArgs = categoryId == null
        ? [DbConstants.syncDeleted]
        : [DbConstants.syncDeleted, categoryId];

    final rows = await db.query(
      DbConstants.tableSubcategories,
      where: where,
      whereArgs: whereArgs,
      orderBy: 'name ASC',
    );
    return rows.map(Subcategory.fromMap).toList();
  }

  /// Vacía todas las tablas de usuario en orden inverso de llaves foráneas.
  Future<void> clearAllUserData() async {
    final db = await database;
    await db.transaction((txn) async {
      for (final table in DbConstants.syncTableOrder.reversed) {
        await txn.delete(table);
      }
    });
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
      _database = null;
    }
  }
}
