import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env_config.dart';
import '../../core/constants/db_constants.dart';
import '../../core/utils/formatters.dart';
import '../local/app_database.dart';
import '../models/models.dart';

/// Estado observable de la sincronización local <-> nube.
class SyncState {
  const SyncState({
    required this.isConfigured,
    required this.isOnline,
    required this.isSyncing,
    required this.pendingCount,
    this.lastSyncAt,
    this.lastError,
  });

  factory SyncState.initial({required bool isConfigured}) => SyncState(
    isConfigured: isConfigured,
    isOnline: false,
    isSyncing: false,
    pendingCount: 0,
  );

  final bool isConfigured;
  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final DateTime? lastSyncAt;
  final String? lastError;

  SyncState copyWith({
    bool? isConfigured,
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    DateTime? lastSyncAt,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncState(
      isConfigured: isConfigured ?? this.isConfigured,
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Contrato remoto para desacoplar Supabase en pruebas y modo Solo Local.
abstract class RemoteSyncAdapter {
  Future<void> upsertRows(String table, List<Map<String, dynamic>> rows);
  Future<List<Map<String, dynamic>>> fetchUpdatedSince(
    String table,
    DateTime? since,
  );
}

/// Implementación real contra PostgreSQL de Supabase.
class SupabaseRemoteAdapter implements RemoteSyncAdapter {
  SupabaseRemoteAdapter(this._client);

  final SupabaseClient _client;

  @override
  Future<void> upsertRows(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    await _client.from(table).upsert(rows, onConflict: DbConstants.colId);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchUpdatedSince(
    String table,
    DateTime? since,
  ) async {
    final baseQuery = _client.from(table).select();
    final response = since == null
        ? await baseQuery.order(DbConstants.colUpdatedAt, ascending: true)
        : await baseQuery
              .gt(DbConstants.colUpdatedAt, AppFormatters.toUtcIso(since))
              .order(DbConstants.colUpdatedAt, ascending: true);

    return List<Map<String, dynamic>>.from(response as List);
  }
}

/// Servicio encargado de sincronizar SQLite con Supabase sin bloquear la UI.
class SyncService {
  SyncService({
    required this._database,
    this._remoteAdapter,
    Connectivity? connectivity,
    Future<SharedPreferences> Function()? prefsLoader,
    bool Function()? isRemoteConfigured,
    String? Function()? currentUserIdProvider,
  }) : _connectivity = connectivity ?? Connectivity(),
       _prefsLoader = prefsLoader ?? SharedPreferences.getInstance,
       _isRemoteConfigured =
           isRemoteConfigured ?? (() => EnvConfig.isSupabaseReady),
       _currentUserIdProvider =
           currentUserIdProvider ??
           (() => EnvConfig.isSupabaseReady
               ? Supabase.instance.client.auth.currentUser?.id
               : null) {
    _state = SyncState.initial(isConfigured: _isRemoteConfigured());
  }

  final AppDatabase _database;
  final RemoteSyncAdapter? _remoteAdapter;
  final Connectivity _connectivity;
  final Future<SharedPreferences> Function() _prefsLoader;
  final bool Function() _isRemoteConfigured;
  final String? Function() _currentUserIdProvider;

  final StreamController<SyncState> _stateController =
      StreamController<SyncState>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  late SyncState _state;
  bool _initialized = false;
  Future<bool>? _inFlightSync;

  SyncState get currentState => _state;
  Stream<SyncState> get stateStream => _stateController.stream;

  void _emit(SyncState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  /// Inicializa estado de red, carga última fecha de sync y escucha reconexiones.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    final prefs = await _prefsLoader();
    final lastSyncIso = prefs.getString(DbConstants.prefLastSyncAt);
    final lastSyncAt = lastSyncIso != null
        ? DateTime.tryParse(lastSyncIso)?.toLocal()
        : null;
    final pendingCount = await _database.countPendingChanges();
    final online = await _checkOnline();

    _emit(
      _state.copyWith(
        isConfigured: _isRemoteConfigured() || _remoteAdapter != null,
        isOnline: online,
        pendingCount: pendingCount,
        lastSyncAt: lastSyncAt,
      ),
    );

    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final hasNetwork = _hasConnection(results);
      _emit(_state.copyWith(isOnline: hasNetwork));
      if (hasNetwork && _state.isConfigured) {
        syncInBackground();
      }
    });

    if (online && _state.isConfigured) {
      syncInBackground();
    }
  }

  /// Dispara sincronización en segundo plano sin bloquear el flujo de la UI.
  void syncInBackground() {
    if (!(_isRemoteConfigured() || _remoteAdapter != null)) return;
    if (_currentUserIdProvider() == null) return;
    unawaited(syncNow());
  }

  /// Indica si existen cambios locales pendientes de subir a la nube.
  Future<bool> hasPendingChanges() async {
    return (await _database.countPendingChanges()) > 0;
  }

  /// Reinicia los metadatos de sincronización al cerrar sesión.
  Future<void> resetSyncMetadata() async {
    final prefs = await _prefsLoader();
    await prefs.remove(DbConstants.prefLastSyncAt);
    _emit(
      SyncState.initial(
        isConfigured: _isRemoteConfigured() || _remoteAdapter != null,
      ).copyWith(isOnline: _state.isOnline),
    );
  }

  /// Actualiza el contador de cambios locales pendientes de subir.
  Future<void> refreshPendingCount() async {
    final count = await _database.countPendingChanges();
    _emit(_state.copyWith(pendingCount: count));
  }

  /// Ejecuta ciclo completo Push -> Pull. Seguro si Supabase no está configurado.
  Future<bool> syncNow() {
    final active = _inFlightSync;
    if (active != null) return active;

    final future = _performSync().whenComplete(() {
      _inFlightSync = null;
    });
    _inFlightSync = future;
    return future;
  }

  Future<bool> _performSync() async {
    final pendingCount = await _database.countPendingChanges();
    final online = await _checkOnline();
    final configured = _isRemoteConfigured() || _remoteAdapter != null;

    if (!configured) {
      _emit(
        _state.copyWith(
          isConfigured: false,
          isOnline: online,
          pendingCount: pendingCount,
          clearError: true,
        ),
      );
      return false;
    }

    final userId = _currentUserIdProvider();
    if (userId == null) {
      _emit(
        _state.copyWith(
          isConfigured: true,
          isOnline: online,
          pendingCount: pendingCount,
          clearError: true,
        ),
      );
      return false;
    }

    if (!online) {
      _emit(
        _state.copyWith(
          isConfigured: true,
          isOnline: false,
          pendingCount: pendingCount,
        ),
      );
      return false;
    }

    final adapter = _resolveAdapter();
    if (adapter == null) {
      _emit(_state.copyWith(isConfigured: false, pendingCount: pendingCount));
      return false;
    }

    _emit(
      _state.copyWith(
        isConfigured: true,
        isOnline: true,
        isSyncing: true,
        pendingCount: pendingCount,
        clearError: true,
      ),
    );

    try {
      final prefs = await _prefsLoader();
      final lastSyncIso = prefs.getString(DbConstants.prefLastSyncAt);
      final lastSyncAt = lastSyncIso != null
          ? DateTime.tryParse(lastSyncIso)
          : null;

      // 1. PUSH: subir registros locales pendientes y eliminados en orden de FK.
      for (final table in DbConstants.syncTableOrder) {
        final rowsToPush = await _database.getRecordsToPush(
          table,
          sinceDeletedIso: lastSyncIso,
        );
        if (rowsToPush.isEmpty) continue;

        final remotePayloads = rowsToPush
            .map(
              (row) => {
                ..._toSupabasePayload(table, row),
                'user_id': userId,
              },
            )
            .toList();
        await adapter.upsertRows(table, remotePayloads);

        final pendingIds = rowsToPush
            .where(
              (row) => row[DbConstants.colSyncStatus] == DbConstants.syncPending,
            )
            .map((row) => row[DbConstants.colId] as String)
            .toList();
        await _database.markPendingAsSynced(table, pendingIds);
      }

      // 2. PULL: descargar cambios recientes desde Supabase.
      var newestRemoteTs = DateTime.now().toUtc();
      for (final table in DbConstants.syncTableOrder) {
        final remoteRows = await adapter.fetchUpdatedSince(table, lastSyncAt);
        if (remoteRows.isEmpty) continue;

        await _database.upsertRemoteBatch(table, remoteRows);
        for (final row in remoteRows) {
          final ts = ModelCodec.parseDateTime(row[DbConstants.colUpdatedAt]);
          if (ts.toUtc().isAfter(newestRemoteTs)) {
            newestRemoteTs = ts.toUtc();
          }
        }
      }

      await prefs.setString(
        DbConstants.prefLastSyncAt,
        AppFormatters.toUtcIso(newestRemoteTs),
      );

      final remainingPending = await _database.countPendingChanges();
      _emit(
        _state.copyWith(
          isSyncing: false,
          pendingCount: remainingPending,
          lastSyncAt: newestRemoteTs.toLocal(),
          clearError: true,
        ),
      );
      return true;
    } catch (e, st) {
      debugPrint('[SyncService] Error durante sincronización: $e\n$st');
      final remainingPending = await _database.countPendingChanges();
      _emit(
        _state.copyWith(
          isSyncing: false,
          pendingCount: remainingPending,
          lastError: e.toString(),
        ),
      );
      return false;
    }
  }

  RemoteSyncAdapter? _resolveAdapter() {
    if (_remoteAdapter != null) return _remoteAdapter;
    if (!EnvConfig.isSupabaseReady) return null;
    return SupabaseRemoteAdapter(Supabase.instance.client);
  }

  Map<String, dynamic> _toSupabasePayload(
    String table,
    Map<String, dynamic> sqliteRow,
  ) {
    return switch (table) {
      DbConstants.tableAccounts => Account.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableCategories => Category.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableSubcategories => Subcategory.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableTransactions => TransactionModel.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableLoans => Loan.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableLoanPayments => LoanPayment.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      DbConstants.tableTransfers => Transfer.fromMap(
        sqliteRow,
      ).toMap(forSupabase: true),
      _ => Map<String, dynamic>.from(sqliteRow),
    };
  }

  Future<bool> _checkOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _hasConnection(results);
    } catch (_) {
      return false;
    }
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.isNotEmpty && !results.contains(ConnectivityResult.none);
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    await _stateController.close();
  }
}

/// Provider de base de datos SQLite local.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

/// Provider del servicio de sincronización offline/nube.
final syncServiceProvider = Provider<SyncService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final service = SyncService(database: db);
  unawaited(service.initialize());
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Notifier reactivo del estado de sincronización para la UI.
class SyncStateNotifier extends Notifier<SyncState> {
  StreamSubscription<SyncState>? _sub;

  @override
  SyncState build() {
    final service = ref.watch(syncServiceProvider);
    _sub?.cancel();
    _sub = service.stateStream.listen((next) {
      state = next;
    });
    ref.onDispose(() {
      _sub?.cancel();
    });
    return service.currentState;
  }

  Future<bool> syncNow() => ref.read(syncServiceProvider).syncNow();

  Future<void> refreshPendingCount() =>
      ref.read(syncServiceProvider).refreshPendingCount();
}

final syncStateProvider = NotifierProvider<SyncStateNotifier, SyncState>(
  SyncStateNotifier.new,
);
