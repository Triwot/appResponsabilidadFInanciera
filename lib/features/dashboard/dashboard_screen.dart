import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/finance_providers.dart';
import '../../../data/repositories/finance_repository.dart';
import '../transactions/transfer_sheet.dart';
import 'widgets/budget_progress_card.dart';
import 'widgets/sync_status_badge.dart';

/// Pantalla principal del Dashboard financiero.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateToLoans,
    required this.onNavigateToReports,
  });

  final VoidCallback onNavigateToLoans;
  final VoidCallback onNavigateToReports;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshotAsync = ref.watch(dashboardSnapshotProvider);

    return Scaffold(
      appBar: AppBar(
        title: const AppLogo(size: 36),
        actions: const [SyncStatusBadge()],
      ),
      body: snapshotAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('No se pudo cargar el resumen: $err'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(dashboardSnapshotProvider),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
        data: (snapshot) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardSnapshotProvider);
            await ref.read(dashboardSnapshotProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _TotalBalanceCard(snapshot: snapshot),
              const SizedBox(height: 12),
              _ExpenseSummarySection(
                expenses: snapshot.expenses,
                onTapYear: onNavigateToReports,
              ),
              const SizedBox(height: 12),
              BudgetProgressCard(
                todayExpense: snapshot.expenses.today,
                monthExpense: snapshot.expenses.month,
              ),
              const SizedBox(height: 12),
              _LoanAlertCard(
                summary: snapshot.loanSummary,
                onTap: onNavigateToLoans,
              ),
              const SizedBox(height: 20),
              _RecentMovementsSection(
                snapshot: snapshot,
                onDeleteTransaction: (item) =>
                    _confirmAndDelete(context, ref, item),
                onDeleteTransfer: (item) =>
                    _confirmAndDeleteTransfer(context, ref, item),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmAndDeleteTransfer(
    BuildContext context,
    WidgetRef ref,
    TransferWithDetails item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar cambio'),
        content: Text(
          '¿Eliminar el cambio "${item.fromAccountName} → ${item.toAccountName}" por ${AppFormatters.formatCurrency(item.transfer.amount)}?',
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

    if (confirmed == true) {
      await ref
          .read(financeControllerProvider)
          .deleteTransfer(item.transfer.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Cambio eliminado')));
      }
    }
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
    TransactionWithDetails item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar movimiento'),
        content: Text(
          '¿Eliminar "${item.subcategoryName ?? item.categoryName}" por ${AppFormatters.formatCurrency(item.transaction.amount)}?',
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

    if (confirmed == true) {
      await ref
          .read(financeControllerProvider)
          .deleteTransaction(item.transaction.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Movimiento eliminado')));
      }
    }
  }
}

class _TotalBalanceCard extends StatelessWidget {
  const _TotalBalanceCard({required this.snapshot});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colorScheme.primary, colorScheme.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saldo disponible total',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.9),
                  ),
                ),
              ),
              Material(
                color: colorScheme.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => showTransferSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.swap_horiz,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Cambiar',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            AppFormatters.formatCurrency(snapshot.totalBalance),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: colorScheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: snapshot.accountBalances.map((ab) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      ab.account.name.toLowerCase().contains('efectivo')
                          ? Icons.payments_outlined
                          : Icons.qr_code_2,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${ab.account.name}: ',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      AppFormatters.formatCurrency(ab.balance),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _ExpenseSummarySection extends StatelessWidget {
  const _ExpenseSummarySection({
    required this.expenses,
    required this.onTapYear,
  });

  final ExpensePeriodTotals expenses;
  final VoidCallback onTapYear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _PeriodStatCard(
                label: 'Hoy',
                amount: expenses.today,
                icon: Icons.today_outlined,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PeriodStatCard(
                label: 'Esta Semana',
                amount: expenses.week,
                icon: Icons.date_range_outlined,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PeriodStatCard(
                label: 'Este Mes',
                amount: expenses.month,
                icon: Icons.calendar_month_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTapYear,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Acumulado del Año',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    AppFormatters.formatCurrency(expenses.year),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PeriodStatCard extends StatelessWidget {
  const _PeriodStatCard({
    required this.label,
    required this.amount,
    required this.icon,
  });

  final String label;
  final double amount;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: colorScheme.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                AppFormatters.formatCurrency(amount),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoanAlertCard extends StatelessWidget {
  const _LoanAlertCard({required this.summary, required this.onTap});

  final LoanSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLoans = summary.totalOwed > 0 && summary.personCount > 0;
    final colorScheme = Theme.of(context).colorScheme;
    final accent = hasLoans
        ? const Color(0xFFD97706)
        : colorScheme.onSurfaceVariant;
    final personLabel = summary.personCount == 1 ? 'persona' : 'personas';

    return Card(
      color: hasLoans
          ? accent.withValues(alpha: 0.08)
          : colorScheme.surfaceContainerLowest,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: accent.withValues(alpha: 0.16),
                child: Icon(Icons.handshake_outlined, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  hasLoans
                      ? 'Me deben: ${AppFormatters.formatCurrency(summary.totalOwed)} (${summary.personCount} $personLabel)'
                      : 'Me deben: ${AppFormatters.formatCurrency(0)} (0 personas)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: hasLoans ? colorScheme.onSurface : accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTransactionsCard extends StatelessWidget {
  const _EmptyTransactionsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'Aún no registraste movimientos',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Toca el botón + para registrar un gasto o ingreso en menos de 5 segundos.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentTransactionTile extends StatelessWidget {
  const _RecentTransactionTile({required this.item, required this.onDelete});

  final TransactionWithDetails item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tx = item.transaction;
    final isIncome = tx.type == TransactionType.income;
    final categoryColor = AppFormatters.colorFromHex(item.categoryColorHex);
    final amountColor = isIncome
        ? const Color(0xFF16A34A)
        : Theme.of(context).colorScheme.error;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: categoryColor.withValues(alpha: 0.15),
          child: Icon(
            AppFormatters.iconFromName(item.categoryIconName),
            color: categoryColor,
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                item.categoryName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (item.subcategoryName != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  item.subcategoryName!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: categoryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          [
            item.accountName,
            AppFormatters.formatRelativeDate(tx.date),
            if (tx.note != null && tx.note!.isNotEmpty) tx.note!,
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppFormatters.formatCurrency(
                isIncome ? tx.amount : -tx.amount,
                showSign: isIncome,
              ),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: amountColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: 'Eliminar',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

sealed class _MovementEntry {
  const _MovementEntry(this.date);
  final DateTime date;
}

class _TxEntry extends _MovementEntry {
  _TxEntry(this.item) : super(item.transaction.date);
  final TransactionWithDetails item;
}

class _TransferEntry extends _MovementEntry {
  _TransferEntry(this.item) : super(item.transfer.date);
  final TransferWithDetails item;
}

class _RecentMovementsSection extends StatelessWidget {
  const _RecentMovementsSection({
    required this.snapshot,
    required this.onDeleteTransaction,
    required this.onDeleteTransfer,
  });

  final DashboardSnapshot snapshot;
  final ValueChanged<TransactionWithDetails> onDeleteTransaction;
  final ValueChanged<TransferWithDetails> onDeleteTransfer;

  @override
  Widget build(BuildContext context) {
    final entries = <_MovementEntry>[
      ...snapshot.recentTransactions.map(_TxEntry.new),
      ...snapshot.recentTransfers.map(_TransferEntry.new),
    ]..sort((a, b) => b.date.compareTo(a.date));

    final visible = entries.take(20).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Últimos movimientos',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (visible.isNotEmpty)
              Text(
                '${visible.length} recientes',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (visible.isEmpty)
          const _EmptyTransactionsCard()
        else
          ...visible.map(
            (entry) => switch (entry) {
              _TxEntry(:final item) => _RecentTransactionTile(
                item: item,
                onDelete: () => onDeleteTransaction(item),
              ),
              _TransferEntry(:final item) => _RecentTransferTile(
                item: item,
                onDelete: () => onDeleteTransfer(item),
              ),
            },
          ),
      ],
    );
  }
}

class _RecentTransferTile extends StatelessWidget {
  const _RecentTransferTile({required this.item, required this.onDelete});

  final TransferWithDetails item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final transfer = item.transfer;
    const transferColor = Color(0xFF2563EB);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: transferColor.withValues(alpha: 0.14),
          child: const Icon(Icons.swap_horiz, color: transferColor),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                '${item.fromAccountName} → ${item.toAccountName}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: transferColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Cambio',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: transferColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          [
            AppFormatters.formatRelativeDate(transfer.date),
            if (transfer.note != null && transfer.note!.isNotEmpty)
              transfer.note!,
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppFormatters.formatCurrency(transfer.amount),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: transferColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: 'Eliminar',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
