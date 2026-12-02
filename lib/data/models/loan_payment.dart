import '../../core/utils/formatters.dart';
import 'sync_status.dart';

/// Abono parcial o pago total recibido para un [Loan].
class LoanPayment {
  const LoanPayment({
    required this.id,
    required this.loanId,
    required this.amount,
    required this.paymentDate,
    required this.accountId,
    this.syncStatus = SyncStatus.pending,
    required this.updatedAt,
  });

  final String id;
  final String loanId;
  final double amount;
  final DateTime paymentDate;
  final String accountId;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  factory LoanPayment.fromMap(Map<String, dynamic> map) {
    return LoanPayment(
      id: map['id'] as String,
      loanId: map['loan_id'] as String,
      amount: ModelCodec.parseDouble(map['amount']),
      paymentDate: ModelCodec.parseDateTime(map['payment_date']),
      accountId: map['account_id'] as String,
      syncStatus: SyncStatus.fromString(map['sync_status'] as String?),
      updatedAt: ModelCodec.parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool forSupabase = false}) {
    return {
      'id': id,
      'loan_id': loanId,
      'amount': amount,
      'payment_date': AppFormatters.toUtcIso(paymentDate),
      'account_id': accountId,
      'sync_status': ModelCodec.encodeSyncStatus(
        syncStatus,
        forSupabase: forSupabase,
      ),
      'updated_at': AppFormatters.toUtcIso(updatedAt),
    };
  }

  LoanPayment copyWith({
    String? id,
    String? loanId,
    double? amount,
    DateTime? paymentDate,
    String? accountId,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return LoanPayment(
      id: id ?? this.id,
      loanId: loanId ?? this.loanId,
      amount: amount ?? this.amount,
      paymentDate: paymentDate ?? this.paymentDate,
      accountId: accountId ?? this.accountId,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
