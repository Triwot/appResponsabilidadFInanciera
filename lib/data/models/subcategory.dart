import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Subcategoría asociada a una [Category].
class Subcategory {
  const Subcategory({
    required this.id,
    required this.categoryId,
    required this.name,
    this.isAntExpense = false,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String categoryId;
  final String name;
  final bool isAntExpense;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory Subcategory.fromMap(Map<String, dynamic> map) {
    return Subcategory(
      id: map['id'] as String,
      categoryId: map['category_id'] as String,
      name: map['name'] as String,
      isAntExpense: ModelCodec.parseBool(map['is_ant_expense']),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'category_id': categoryId,
      'name': name,
      'is_ant_expense': ModelCodec.encodeBool(
        isAntExpense,
        forSupabase: forSupabase,
      ),
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }

  Subcategory copyWith({
    String? id,
    String? categoryId,
    String? name,
    bool? isAntExpense,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return Subcategory(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      isAntExpense: isAntExpense ?? this.isAntExpense,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
