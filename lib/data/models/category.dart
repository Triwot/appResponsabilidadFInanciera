import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Categoría principal de gasto o ingreso.
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.type,
    required this.iconName,
    required this.colorHex,
    this.isAntExpense = false,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final TransactionType type;
  final String iconName;
  final String colorHex;
  final bool isAntExpense;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as String,
      name: map['name'] as String,
      type: TransactionType.fromString(map['type'] as String?),
      iconName: map['icon_name'] as String,
      colorHex: map['color_hex'] as String,
      isAntExpense: ModelCodec.parseBool(map['is_ant_expense']),
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'name': name,
      'type': type.value,
      'icon_name': iconName,
      'color_hex': colorHex,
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

  Category copyWith({
    String? id,
    String? name,
    TransactionType? type,
    String? iconName,
    String? colorHex,
    bool? isAntExpense,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconName: iconName ?? this.iconName,
      colorHex: colorHex ?? this.colorHex,
      isAntExpense: isAntExpense ?? this.isAntExpense,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
