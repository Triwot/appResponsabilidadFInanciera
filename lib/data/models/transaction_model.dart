import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Transacción de gasto o ingreso registrada por el usuario.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    this.subcategoryId,
    required this.accountId,
    this.note,
    required this.date,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final TransactionType type;
  final double amount;
  final String categoryId;
  final String? subcategoryId;
  final String accountId;
  final String? note;
  final DateTime date;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] as String,
      type: TransactionType.fromString(map['type'] as String?),
      amount: ModelCodec.parseDouble(map['amount']),
      categoryId: map['category_id'] as String,
      subcategoryId: map['subcategory_id'] as String?,
      accountId: map['account_id'] as String,
      note: map['note'] as String?,
      date: ModelCodec.parseDateTime(map['date']),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'type': type.value,
      'amount': amount,
      'category_id': categoryId,
      'subcategory_id': subcategoryId,
      'account_id': accountId,
      'note': note,
      'date': AppFormatters.toUtcIso(date),
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }

  TransactionModel copyWith({
    String? id,
    TransactionType? type,
    double? amount,
    String? categoryId,
    String? subcategoryId,
    bool clearSubcategory = false,
    String? accountId,
    String? note,
    bool clearNote = false,
    DateTime? date,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId:
          clearSubcategory ? null : (subcategoryId ?? this.subcategoryId),
      accountId: accountId ?? this.accountId,
      note: clearNote ? null : (note ?? this.note),
      date: date ?? this.date,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
