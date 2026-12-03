import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/repositories/reports_repository.dart';

/// Abre el desglose detallado de subcategorías y movimientos de una categoría.
Future<void> showCategoryDrilldownSheet(
  BuildContext context, {
  required CategoryExpenseReport report,
  required String periodLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        CategoryDrilldownSheet(report: report, periodLabel: periodLabel),
  );
}

class CategoryDrilldownSheet extends StatelessWidget {
  const CategoryDrilldownSheet({
    super.key,
    required this.report,
    required this.periodLabel,
  });

  final CategoryExpenseReport report;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    final categoryColor = AppFormatters.colorFromHex(report.colorHex);
    final colorScheme = Theme.of(context).colorScheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            AppFormatters.sheetBottomPadding(context),
          ),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: categoryColor.withValues(alpha: 0.16),
                  child: Icon(
                    AppFormatters.iconFromName(report.iconName),
                    color: categoryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.categoryName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '$periodLabel · ${report.percentage.toStringAsFixed(1)}% del gasto',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  AppFormatters.formatCurrency(report.totalAmount),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: categoryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Desglose por subcategoría',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...report.subcategories.map((sub) {
              final ratio = (sub.percentageOfCategory / 100).clamp(0.0, 1.0);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sub.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${sub.percentageOfCategory.toStringAsFixed(1)}% · ${AppFormatters.formatCurrency(sub.totalAmount)}',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          color: categoryColor,
                          backgroundColor: categoryColor.withValues(
                            alpha: 0.14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${sub.transactionCount} ${sub.transactionCount == 1 ? "movimiento" : "movimientos"}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 14),
            Text(
              'Movimientos del período (${report.transactions.length})',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...report.transactions.map((item) {
              final tx = item.transaction;
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text(
                    item.subcategoryName ?? item.categoryName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    [
                      item.accountName,
                      AppFormatters.formatDateTimeShort(tx.date),
                      if (tx.note != null && tx.note!.isNotEmpty) tx.note!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    AppFormatters.formatCurrency(tx.amount),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
