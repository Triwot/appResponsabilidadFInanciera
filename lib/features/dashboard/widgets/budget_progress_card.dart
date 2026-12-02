import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/repositories/budget_repository.dart';
import '../../../data/repositories/finance_providers.dart';

/// Tarjeta de progreso de presupuesto diario y mensual (semáforo verde/amarillo/rojo).
class BudgetProgressCard extends ConsumerWidget {
  const BudgetProgressCard({
    super.key,
    required this.todayExpense,
    required this.monthExpense,
  });

  final double todayExpense;
  final double monthExpense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(budgetSettingsProvider);
    final settings = settingsAsync.value ?? const BudgetSettings();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showBudgetLimitsDialog(context, ref, settings),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.speed_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Control de presupuesto',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    settings.hasAnyLimit ? 'Editar' : 'Configurar',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (!settings.hasAnyLimit) ...[
                const SizedBox(height: 8),
                Text(
                  'Define un límite diario o mensual opcional en Bs. para activar el semáforo de gasto.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else ...[
                if (settings.dailyLimit != null && settings.dailyLimit! > 0) ...[
                  const SizedBox(height: 12),
                  _BudgetBar(
                    label: 'Diario',
                    spent: todayExpense,
                    limit: settings.dailyLimit!,
                  ),
                ],
                if (settings.monthlyLimit != null &&
                    settings.monthlyLimit! > 0) ...[
                  const SizedBox(height: 12),
                  _BudgetBar(
                    label: 'Mensual',
                    spent: monthExpense,
                    limit: settings.monthlyLimit!,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Diálogo compartido para editar límites de presupuesto diario y mensual en Bs.
Future<void> showBudgetLimitsDialog(
  BuildContext context,
  WidgetRef ref,
  BudgetSettings current,
) async {
  final dailyCtrl = TextEditingController(
    text: current.dailyLimit != null
        ? current.dailyLimit!.toStringAsFixed(0)
        : '',
  );
  final monthlyCtrl = TextEditingController(
    text: current.monthlyLimit != null
        ? current.monthlyLimit!.toStringAsFixed(0)
        : '',
  );

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Presupuesto límite (Bs.)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: dailyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Límite diario (opcional)',
              prefixText: 'Bs. ',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: monthlyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Límite mensual (opcional)',
              prefixText: 'Bs. ',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    final daily = double.tryParse(dailyCtrl.text.replaceAll(',', '.').trim());
    final monthly = double.tryParse(
      monthlyCtrl.text.replaceAll(',', '.').trim(),
    );
    await ref
        .read(budgetSettingsProvider.notifier)
        .updateLimits(dailyLimit: daily, monthlyLimit: monthly);
  }

  dailyCtrl.dispose();
  monthlyCtrl.dispose();
}

class _BudgetBar extends StatelessWidget {
  const _BudgetBar({
    required this.label,
    required this.spent,
    required this.limit,
  });

  final String label;
  final double spent;
  final double limit;

  @override
  Widget build(BuildContext context) {
    final ratio = limit > 0 ? (spent / limit) : 0.0;
    final clamped = ratio.clamp(0.0, 1.0);
    final color = _trafficColor(ratio);
    final pct = (ratio * 100).toStringAsFixed(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$label ($pct%)',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              '${AppFormatters.formatCurrency(spent)} / ${AppFormatters.formatCurrency(limit)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.16),
          ),
        ),
      ],
    );
  }

  static Color _trafficColor(double ratio) {
    if (ratio >= 0.9) return const Color(0xFFDC2626); // Rojo
    if (ratio >= 0.7) return const Color(0xFFD97706); // Amarillo / Ámbar
    return const Color(0xFF16A34A); // Verde
  }
}
