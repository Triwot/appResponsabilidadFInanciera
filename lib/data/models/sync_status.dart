import '../../core/constants/db_constants.dart';
import '../../core/utils/formatters.dart';

/// Estado de sincronización de un registro local respecto a Supabase.
enum SyncStatus {
  pending(DbConstants.syncPending),
  synced(DbConstants.syncSynced),
  deleted(DbConstants.syncDeleted);

  const SyncStatus(this.value);
  final String value;

  static SyncStatus fromString(String? raw) {
    return switch (raw) {
      DbConstants.syncSynced => SyncStatus.synced,
      DbConstants.syncDeleted => SyncStatus.deleted,
      _ => SyncStatus.pending,
    };
  }
}

/// Tipo de movimiento o categoría financiera.
enum TransactionType {
  expense('expense'),
  income('income');

  const TransactionType(this.value);
  final String value;

  static TransactionType fromString(String? raw) {
    return raw == 'income' ? TransactionType.income : TransactionType.expense;
  }
}

/// Estado de cobro de un préstamo.
enum LoanStatus {
  pending('pending'),
  partial('partial'),
  paid('paid');

  const LoanStatus(this.value);
  final String value;

  static LoanStatus fromString(String? raw) {
    return switch (raw) {
      'partial' => LoanStatus.partial,
      'paid' => LoanStatus.paid,
      _ => LoanStatus.pending,
    };
  }
}

/// Utilidades compartidas de serialización entre SQLite y Supabase.
abstract final class ModelCodec {
  static bool parseBool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final lower = raw.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }

  static Object encodeBool(bool value, {required bool forSupabase}) {
    return forSupabase ? value : (value ? 1 : 0);
  }

  static String encodeSyncStatus(
    SyncStatus status, {
    required bool forSupabase,
  }) {
    if (forSupabase && status == SyncStatus.pending) {
      return SyncStatus.synced.value;
    }
    return status.value;
  }

  static double parseDouble(Object? raw, {double fallback = 0.0}) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? fallback;
    return fallback;
  }

  static DateTime parseDateTime(Object? raw) {
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.isNotEmpty) {
      return AppFormatters.parseIsoLocal(raw);
    }
    return DateTime.now();
  }

  static DateTime? parseNullableDateTime(Object? raw) {
    if (raw == null) return null;
    if (raw is String && raw.isEmpty) return null;
    return parseDateTime(raw);
  }
}
