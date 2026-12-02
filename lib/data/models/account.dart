import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Billetera o cuenta de origen/destino (ej. Efectivo, Banco / QR).
class Account {
  const Account({
    required this.id,
    required this.name,
    this.initialBalance = 0.0,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final double initialBalance;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory Account.fromMap(Map<String, dynamic> map) {
    return Account(
      id: map['id'] as String,
      name: map['name'] as String,
      initialBalance: ModelCodec.parseDouble(map['initial_balance']),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'name': name,
      'initial_balance': initialBalance,
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }

  Account copyWith({
    String? id,
    String? name,
    double? initialBalance,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      initialBalance: initialBalance ?? this.initialBalance,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
