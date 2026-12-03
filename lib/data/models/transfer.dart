import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Transferencia / cambio de dinero entre cuentas propias.
/// No se considera gasto ni ingreso: solo mueve saldo de una cuenta a otra.
class Transfer {
  const Transfer({
    required this.id,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amount,
    this.note,
    required this.date,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String fromAccountId;
  final String toAccountId;
  final double amount;
  final String? note;
  final DateTime date;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory Transfer.fromMap(Map<String, dynamic> map) {
    return Transfer(
      id: map['id'] as String,
      fromAccountId: map['from_account_id'] as String,
      toAccountId: map['to_account_id'] as String,
      amount: ModelCodec.parseDouble(map['amount']),
      note: map['note'] as String?,
      date: ModelCodec.parseDateTime(map['date']),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'from_account_id': fromAccountId,
      'to_account_id': toAccountId,
      'amount': amount,
      'note': note,
      'date': AppFormatters.toUtcIso(date),
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }
}
