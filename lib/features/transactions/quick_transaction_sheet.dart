import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/repositories/finance_providers.dart';
import 'transfer_sheet.dart';

enum _QuickEntryMode { expense, income, transfer }

/// Abre el modal de Registro Rápido (< 5 segundos).
Future<void> showQuickTransactionSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const QuickTransactionSheet(),
  );
}

class QuickTransactionSheet extends ConsumerStatefulWidget {
  const QuickTransactionSheet({super.key});

  @override
  ConsumerState<QuickTransactionSheet> createState() =>
      _QuickTransactionSheetState();
}

class _QuickTransactionSheetState extends ConsumerState<QuickTransactionSheet> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  _QuickEntryMode _mode = _QuickEntryMode.expense;
  String? _selectedAccountId;
  String? _selectedCategoryId;
  String? _selectedSubcategoryId;
  DateTime _selectedDate = DateTime.now();
  bool _saving = false;
  String? _validationError;

  TransactionType get _type => _mode == _QuickEntryMode.income
      ? TransactionType.income
      : TransactionType.expense;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final subcategoriesAsync = ref.watch(subcategoriesProvider);

    final accounts = accountsAsync.value ?? const <Account>[];
    final allCategories = categoriesAsync.value ?? const <Category>[];
    final allSubcategories = subcategoriesAsync.value ?? const <Subcategory>[];

    // Cuenta por defecto: "Efectivo" (por nombre) o la primera disponible.
    _selectedAccountId ??= _resolveDefaultAccountId(accounts);

    final filteredCategories = allCategories
        .where((c) => c.type == _type)
        .toList();

    final selectedCategory = filteredCategories.cast<Category?>().firstWhere(
      (c) => c?.id == _selectedCategoryId,
      orElse: () => null,
    );

    final categorySubcategories = selectedCategory == null
        ? const <Subcategory>[]
        : allSubcategories
              .where((s) => s.categoryId == selectedCategory.id)
              .toList();

    final bottomPadding = AppFormatters.sheetBottomPadding(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Registro rápido',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(_dateChipLabel(_selectedDate)),
                  onPressed: _pickDate,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 1. Selector Gasto / Ingreso / Cambio
            SegmentedButton<_QuickEntryMode>(
              segments: const [
                ButtonSegment(
                  value: _QuickEntryMode.expense,
                  icon: Icon(Icons.arrow_upward_rounded),
                  label: Text('Gasto'),
                ),
                ButtonSegment(
                  value: _QuickEntryMode.income,
                  icon: Icon(Icons.arrow_downward_rounded),
                  label: Text('Ingreso'),
                ),
                ButtonSegment(
                  value: _QuickEntryMode.transfer,
                  icon: Icon(Icons.swap_horiz),
                  label: Text('Cambio'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) {
                setState(() {
                  _mode = selection.first;
                  _selectedCategoryId = null;
                  _selectedSubcategoryId = null;
                  _validationError = null;
                });
              },
            ),
            const SizedBox(height: 12),

            if (_mode == _QuickEntryMode.transfer)
              TransferForm(date: _selectedDate)
            else ...[
              // 2. Selector de Cuenta
            if (accounts.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: accounts.map((account) {
                  final selected = account.id == _selectedAccountId;
                  return ChoiceChip(
                    avatar: Icon(
                      account.name.toLowerCase().contains('efectivo')
                          ? Icons.payments_outlined
                          : Icons.qr_code_2,
                      size: 16,
                    ),
                    label: Text(account.name),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _selectedAccountId = account.id;
                        _validationError = null;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],

            // 3. Campo grande de monto en Bs.
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixText: 'Bs. ',
                prefixStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
                hintText: '0.00',
                labelText: 'Monto',
              ),
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
            ),
            const SizedBox(height: 16),

            // 4. Grid de Categorías
            Text(
              'Categoría',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredCategories.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 120,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.12,
              ),
              itemBuilder: (context, index) {
                final category = filteredCategories[index];
                final isSelected = category.id == _selectedCategoryId;
                final color = AppFormatters.colorFromHex(category.colorHex);

                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() {
                      _selectedCategoryId = category.id;
                      _selectedSubcategoryId = null;
                      _validationError = null;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? color.withValues(alpha: 0.16)
                          : Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest
                                .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? color : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: color.withValues(alpha: 0.16),
                          child: Icon(
                            AppFormatters.iconFromName(category.iconName),
                            color: color,
                            size: 20,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          category.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // 5. Chips de Subcategorías + "+ Nueva" al tocar una categoría
            if (selectedCategory != null) ...[
              const SizedBox(height: 14),
              Text(
                'Subcategoría (${selectedCategory.name})',
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ...categorySubcategories.map((sub) {
                    final selected = sub.id == _selectedSubcategoryId;
                    return ChoiceChip(
                      label: Text(sub.name),
                      selected: selected,
                      onSelected: (value) {
                        setState(() {
                          _selectedSubcategoryId = value ? sub.id : null;
                        });
                      },
                    );
                  }),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: const Text('+ Nueva'),
                    onPressed: () =>
                        _showAddSubcategoryDialog(selectedCategory),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 14),

            // 6. Nota corta opcional
            TextField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nota corta (opcional)',
                hintText: 'Ej. Minibús a la U, almuerzo...',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),

            if (_validationError != null) ...[
              const SizedBox(height: 10),
              Text(
                _validationError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: 16),

            // 7. Botón guardar
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                _type == TransactionType.expense
                    ? 'Guardar Gasto'
                    : 'Guardar Ingreso',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }

  String? _resolveDefaultAccountId(List<Account> accounts) {
    if (accounts.isEmpty) return null;
    for (final a in accounts) {
      if (a.name.toLowerCase().contains('efectivo')) return a.id;
    }
    return accounts.first.id;
  }

  String _dateChipLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final chosen = DateTime(date.year, date.month, date.day);
    final diff = today.difference(chosen).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    return AppFormatters.formatShortDate(date);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      final now = DateTime.now();
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          now.hour,
          now.minute,
        );
      });
    }
  }

  Future<void> _showAddSubcategoryDialog(Category category) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Nueva subcategoría en ${category.name}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej. Delivery, Café, Peaje...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (name == null || name.isEmpty || !mounted) return;
    final created = await ref
        .read(financeControllerProvider)
        .addSubcategory(
          categoryId: category.id,
          name: name,
          isAntExpense: category.isAntExpense,
        );
    if (mounted) {
      setState(() {
        _selectedSubcategoryId = created.id;
      });
    }
  }

  Future<void> _submit() async {
    final parsedAmount = double.tryParse(
      _amountCtrl.text.replaceAll(',', '.').trim(),
    );
    if (parsedAmount == null || parsedAmount <= 0) {
      setState(() => _validationError = 'Ingresa un monto mayor a Bs. 0');
      return;
    }
    if (_selectedAccountId == null) {
      setState(() => _validationError = 'Selecciona una cuenta');
      return;
    }
    if (_selectedCategoryId == null) {
      setState(() => _validationError = 'Selecciona una categoría');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(financeControllerProvider)
          .addTransaction(
            type: _type,
            amount: parsedAmount,
            categoryId: _selectedCategoryId!,
            subcategoryId: _selectedSubcategoryId,
            accountId: _selectedAccountId!,
            note: _noteCtrl.text,
            date: _selectedDate,
          );
      if (mounted) {
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${_type == TransactionType.expense ? "Gasto" : "Ingreso"} registrado (${AppFormatters.formatCurrency(parsedAmount)})',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
