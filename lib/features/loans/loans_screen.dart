import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/repositories/finance_providers.dart';
import '../../data/repositories/loan_repository.dart';
import 'widgets/new_loan_sheet.dart';
import 'widgets/register_payment_sheet.dart';

enum _LoanFilter { pending, paid }

/// Módulo de seguimiento de préstamos ("¿Quién me debe?").
class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});

  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  _LoanFilter _filter = _LoanFilter.pending;

  @override
  Widget build(BuildContext context) {
    final loansAsync = ref.watch(loansListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Préstamos'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => showNewLoanSheet(context),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Prestar'),
            ),
          ),
        ],
      ),
      body: loansAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Error al cargar préstamos: $err'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(loansListProvider),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
        data: (allLoans) {
          final pendingLoans = allLoans
              .where((d) => d.loan.status != LoanStatus.paid)
              .toList();
          final paidLoans = allLoans
              .where((d) => d.loan.status == LoanStatus.paid)
              .toList();

          final totalOwed = pendingLoans.fold<double>(
            0.0,
            (sum, item) => sum + item.loan.remainingAmount,
          );
          final pendingPeopleCount = pendingLoans
              .map((d) => d.loan.personName.trim().toLowerCase())
              .toSet()
              .length;

          final visibleLoans = _filter == _LoanFilter.pending
              ? pendingLoans
              : paidLoans;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(loansListProvider);
              await ref.read(loansListProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                _LoansSummaryBanner(
                  totalOwed: totalOwed,
                  personCount: pendingPeopleCount,
                ),
                const SizedBox(height: 12),
                SegmentedButton<_LoanFilter>(
                  segments: [
                    ButtonSegment(
                      value: _LoanFilter.pending,
                      icon: const Icon(Icons.schedule_outlined),
                      label: Text('Pendientes (${pendingLoans.length})'),
                    ),
                    ButtonSegment(
                      value: _LoanFilter.paid,
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text('Pagados (${paidLoans.length})'),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (selection) {
                    setState(() => _filter = selection.first);
                  },
                ),
                const SizedBox(height: 12),
                if (visibleLoans.isEmpty)
                  _EmptyLoansCard(
                    filter: _filter,
                    onCreateTap: () => showNewLoanSheet(context),
                  )
                else
                  ...visibleLoans.map(
                    (details) => _LoanCard(
                      details: details,
                      onRegisterPayment: () =>
                          showRegisterPaymentSheet(context, details),
                      onDelete: () => _confirmDelete(details),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(LoanWithDetails details) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar préstamo'),
        content: Text(
          '¿Eliminar el préstamo de ${details.loan.personName} por ${AppFormatters.formatCurrency(details.loan.totalAmount)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(loanControllerProvider).deleteLoan(details.loan.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Préstamo eliminado')));
      }
    }
  }
}

class _LoansSummaryBanner extends StatelessWidget {
  const _LoansSummaryBanner({
    required this.totalOwed,
    required this.personCount,
  });

  final double totalOwed;
  final int personCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final personLabel = personCount == 1 ? 'persona' : 'personas';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: colorScheme.primary,
            child: Icon(
              Icons.handshake_outlined,
              color: colorScheme.onPrimary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿Quién me debe?',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppFormatters.formatCurrency(totalOwed),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$personCount $personLabel con saldo pendiente',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onPrimaryContainer.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({
    required this.details,
    required this.onRegisterPayment,
    required this.onDelete,
  });

  final LoanWithDetails details;
  final VoidCallback onRegisterPayment;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final loan = details.loan;
    final colorScheme = Theme.of(context).colorScheme;
    final progress = loan.totalAmount > 0
        ? (loan.paidAmount / loan.totalAmount).clamp(0.0, 1.0)
        : 0.0;
    final isOverdue = _isOverdue(loan);

    final (String statusText, Color statusColor) = switch (loan.status) {
      LoanStatus.pending => ('Pendiente', const Color(0xFFD97706)),
      LoanStatus.partial => ('Parcial', colorScheme.primary),
      LoanStatus.paid => ('Pagado', const Color(0xFF16A34A)),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    loan.personName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 19),
                  tooltip: 'Eliminar préstamo',
                  onPressed: onDelete,
                ),
              ],
            ),
            if (loan.reason != null && loan.reason!.isNotEmpty) ...[
              Text(
                loan.reason!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: _AmountColumn(
                    label: 'Prestado',
                    value: AppFormatters.formatCurrency(loan.totalAmount),
                  ),
                ),
                Expanded(
                  child: _AmountColumn(
                    label: 'Pagado',
                    value: AppFormatters.formatCurrency(loan.paidAmount),
                    color: const Color(0xFF16A34A),
                  ),
                ),
                Expanded(
                  child: _AmountColumn(
                    label: 'Restante',
                    value: AppFormatters.formatCurrency(loan.remainingAmount),
                    color: loan.remainingAmount > 0
                        ? statusColor
                        : const Color(0xFF16A34A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                color: statusColor,
                backgroundColor: statusColor.withValues(alpha: 0.14),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _MetaItem(
                  icon: Icons.account_balance_wallet_outlined,
                  text: 'Origen: ${details.accountName}',
                ),
                _MetaItem(
                  icon: Icons.calendar_today_outlined,
                  text: 'Fecha: ${AppFormatters.formatShortDate(loan.loanDate)}',
                ),
                if (loan.dueDate != null)
                  _MetaItem(
                    icon: isOverdue
                        ? Icons.warning_amber_rounded
                        : Icons.event_outlined,
                    text: isOverdue
                        ? 'Vencido: ${AppFormatters.formatShortDate(loan.dueDate!)}'
                        : 'Cobro: ${AppFormatters.formatShortDate(loan.dueDate!)}',
                    color: isOverdue ? colorScheme.error : null,
                    bold: isOverdue,
                  ),
              ],
            ),
            if (loan.status != LoanStatus.paid) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: onRegisterPayment,
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Registrar pago'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                ),
              ),
            ],
            if (details.payments.isNotEmpty) ...[
              const SizedBox(height: 4),
              Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  title: Text(
                    'Historial de abonos (${details.payments.length})',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  children: details.payments.map((item) {
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: const Icon(
                        Icons.subdirectory_arrow_right,
                        size: 18,
                      ),
                      title: Text(
                        AppFormatters.formatCurrency(item.payment.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${item.accountName} · ${AppFormatters.formatShortDate(item.payment.paymentDate)}',
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool _isOverdue(Loan loan) {
    if (loan.status == LoanStatus.paid || loan.dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueLocal = loan.dueDate!.toLocal();
    final dueDay = DateTime(dueLocal.year, dueLocal.month, dueLocal.day);
    return dueDay.isBefore(today);
  }
}

class _AmountColumn extends StatelessWidget {
  const _AmountColumn({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    this.color,
    this.bold = false,
  });

  final IconData icon;
  final String text;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: effectiveColor),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: effectiveColor,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}

class _EmptyLoansCard extends StatelessWidget {
  const _EmptyLoansCard({required this.filter, required this.onCreateTap});

  final _LoanFilter filter;
  final VoidCallback onCreateTap;

  @override
  Widget build(BuildContext context) {
    final isPending = filter == _LoanFilter.pending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              isPending ? Icons.handshake_outlined : Icons.verified_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              isPending
                  ? 'No tienes préstamos pendientes'
                  : 'Aún no hay préstamos pagados',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (isPending) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: onCreateTap,
                icon: const Icon(Icons.add),
                label: const Text('Registrar primer préstamo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
