import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Préstamo de dinero realizado a una persona ("¿Quién me debe?").
class Loan {
  const Loan({
    required this.id,
    required this.personName,
    required this.totalAmount,
    this.paidAmount = 0.0,
    this.reason,
    required this.loanDate,
    this.dueDate,
    this.status = LoanStatus.pending,
    required this.accountId,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String personName;
  final double totalAmount;
  final double paidAmount;
  final String? reason;
  final DateTime loanDate;
  final DateTime? dueDate;
  final LoanStatus status;
  final String accountId;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  /// Saldo pendiente por cobrar en Bs.
  double get remainingAmount =>
      (totalAmount - paidAmount).clamp(0.0, double.infinity);

  factory Loan.fromMap(Map<String, dynamic> map) {
    return Loan(
      id: map['id'] as String,
      personName: map['person_name'] as String,
      totalAmount: ModelCodec.parseDouble(map['total_amount']),
      paidAmount: ModelCodec.parseDouble(map['paid_amount']),
      reason: map['reason'] as String?,
      loanDate: ModelCodec.parseDateTime(map['loan_date']),
      dueDate: ModelCodec.parseNullableDateTime(map['due_date']),
      status: LoanStatus.fromString(map['status'] as String?),
      accountId: map['account_id'] as String,
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'person_name': personName,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'reason': reason,
      'loan_date': AppFormatters.toUtcIso(loanDate),
      'due_date': dueDate != null ? AppFormatters.toUtcIso(dueDate!) : null,
      'status': status.value,
      'account_id': accountId,
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }

  Loan copyWith({
    String? id,
    String? personName,
    double? totalAmount,
    double? paidAmount,
    String? reason,
    bool clearReason = false,
    DateTime? loanDate,
    DateTime? dueDate,
    bool clearDueDate = false,
    LoanStatus? status,
    String? accountId,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return Loan(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      reason: clearReason ? null : (reason ?? this.reason),
      loanDate: loanDate ?? this.loanDate,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      status: status ?? this.status,
      accountId: accountId ?? this.accountId,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
