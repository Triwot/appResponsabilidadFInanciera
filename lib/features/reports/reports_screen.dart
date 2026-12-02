import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/repositories/finance_providers.dart';
import '../../data/repositories/reports_repository.dart';
import 'widgets/category_drilldown_sheet.dart';

/// Pantalla de Reportes y Analítica por período y categoría.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.month;
  late DateTime _anchorDate;
  int? _touchedIndex;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _anchorDate = DateTime(now.year, now.month, now.day);
  }

  void _shift(int delta) {
    setState(() {
      _anchorDate = ReportsRepository.shiftAnchor(_period, _anchorDate, delta);
      _touchedIndex = null;
    });
  }

  void _resetToNow() {
    final now = DateTime.now();
    setState(() {
      _anchorDate = DateTime(now.year, now.month, now.day);
      _touchedIndex = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filterKey = (period: _period, anchorDate: _anchorDate);
    final reportAsync = ref.watch(periodReportProvider(filterKey));

    return Scaffold(
      appBar: AppBar(title: const Text('Reportes y Analítica')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          SegmentedButton<ReportPeriod>(
            segments: const [
              ButtonSegment(value: ReportPeriod.day, label: Text('Día')),
              ButtonSegment(value: ReportPeriod.week, label: Text('Semana')),
              ButtonSegment(value: ReportPeriod.month, label: Text('Mes')),
              ButtonSegment(value: ReportPeriod.year, label: Text('Año')),
            ],
            selected: {_period},
            onSelectionChanged: (selection) {
              setState(() {
                _period = selection.first;
                _touchedIndex = null;
              });
            },
          ),
          const SizedBox(height: 10),
          reportAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('Error generando reporte: $err')),
            ),
            data: (report) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PeriodNavigator(
                  label: report.range.label,
                  onPrevious: () => _shift(-1),
                  onNext: () => _shift(1),
                  onReset: _resetToNow,
                ),
                const SizedBox(height: 12),
                _BalanceSummaryRow(report: report),
                const SizedBox(height: 12),
                _AntExpenseDetectorCard(report: report),
                const SizedBox(height: 14),
                if (report.categoryBreakdown.isEmpty)
                  const _EmptyReportCard()
                else ...[
                  _CategoryPieChartCard(
                    report: report,
                    touchedIndex: _touchedIndex,
                    onTouchIndex: (index) =>
                        setState(() => _touchedIndex = index),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Ranking de gastos por categoría (toca para desglose)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...report.categoryBreakdown.map(
                    (cat) => _CategoryRankingTile(
                      category: cat,
                      onTap: () => showCategoryDrilldownSheet(
                        context,
                        report: cat,
                        periodLabel: report.range.label,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    required this.onReset,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Período anterior',
              onPressed: onPrevious,
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onReset,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Período siguiente',
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceSummaryRow extends StatelessWidget {
  const _BalanceSummaryRow({required this.report});

  final PeriodReport report;

  @override
  Widget build(BuildContext context) {
    final netPositive = report.netBalance >= 0;
    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            label: 'Ingresos',
            amount: report.totalIncome,
            color: const Color(0xFF16A34A),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricCard(
            label: 'Gastos',
            amount: report.totalExpense,
            color: Theme.of(context).colorScheme.error,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricCard(
            label: netPositive ? 'Ahorro neto' : 'Déficit',
            amount: report.netBalance,
            color: netPositive
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.error,
            showSign: netPositive,
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.amount,
    required this.color,
    this.showSign = false,
  });

  final String label;
  final double amount;
  final Color color;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                AppFormatters.formatCurrency(amount, showSign: showSign),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AntExpenseDetectorCard extends StatelessWidget {
  const _AntExpenseDetectorCard({required this.report});

  final PeriodReport report;

  @override
  Widget build(BuildContext context) {
    const antColor = Color(0xFFE11D48);
    final hasAnt = report.antExpenseTotal > 0;
    final pct = report.antExpensePercentage.toStringAsFixed(1);

    return Card(
      color: hasAnt ? antColor.withValues(alpha: 0.08) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: antColor.withValues(alpha: 0.16),
              child: const Icon(Icons.bug_report, color: antColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detector de Gastos Hormiga',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasAnt
                        ? '$pct% de tus gastos (${report.antExpenseCount} ${report.antExpenseCount == 1 ? "compra pequeña" : "compras pequeñas"})'
                        : 'Sin gastos hormiga registrados en este período',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              AppFormatters.formatCurrency(report.antExpenseTotal),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: hasAnt
                    ? antColor
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPieChartCard extends StatelessWidget {
  const _CategoryPieChartCard({
    required this.report,
    required this.touchedIndex,
    required this.onTouchIndex,
  });

  final PeriodReport report;
  final int? touchedIndex;
  final ValueChanged<int?> onTouchIndex;

  @override
  Widget build(BuildContext context) {
    final categories = report.categoryBreakdown;
    final activeCategory =
        (touchedIndex != null &&
            touchedIndex! >= 0 &&
            touchedIndex! < categories.length)
        ? categories[touchedIndex!]
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Distribución de gastos',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      centerSpaceRadius: 56,
                      sectionsSpace: 2,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (!event.isInterestedForInteractions ||
                              response == null ||
                              response.touchedSection == null) {
                            onTouchIndex(null);
                            return;
                          }
                          onTouchIndex(
                            response.touchedSection!.touchedSectionIndex,
                          );
                        },
                      ),
                      sections: List.generate(categories.length, (index) {
                        final item = categories[index];
                        final isTouched = index == touchedIndex;
                        final color = AppFormatters.colorFromHex(item.colorHex);
                        return PieChartSectionData(
                          color: color,
                          value: item.totalAmount,
                          radius: isTouched ? 58 : 50,
                          title: item.percentage >= 8
                              ? '${item.percentage.toStringAsFixed(0)}%'
                              : '',
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      }),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        activeCategory?.categoryName ?? 'Total gasto',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppFormatters.formatCurrency(
                          activeCategory?.totalAmount ?? report.totalExpense,
                        ),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryRankingTile extends StatelessWidget {
  const _CategoryRankingTile({required this.category, required this.onTap});

  final CategoryExpenseReport category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppFormatters.colorFromHex(category.colorHex);
    final ratio = (category.percentage / 100).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.16),
                child: Icon(
                  AppFormatters.iconFromName(category.iconName),
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            category.categoryName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '${category.percentage.toStringAsFixed(1)}%',
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppFormatters.formatCurrency(category.totalAmount),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyReportCard extends StatelessWidget {
  const _EmptyReportCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.pie_chart_outline_rounded,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'Sin gastos en este período',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Cambia de período o registra tus primeros gastos con el botón +.',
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
