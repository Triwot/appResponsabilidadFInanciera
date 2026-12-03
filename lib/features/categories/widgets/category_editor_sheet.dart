import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/finance_providers.dart';

/// Abre el modal para crear o editar una [Category].
Future<void> showCategoryEditorSheet(
  BuildContext context, {
  Category? existing,
  TransactionType initialType = TransactionType.expense,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        CategoryEditorSheet(existing: existing, initialType: initialType),
  );
}

class CategoryEditorSheet extends ConsumerStatefulWidget {
  const CategoryEditorSheet({
    super.key,
    this.existing,
    this.initialType = TransactionType.expense,
  });

  final Category? existing;
  final TransactionType initialType;

  @override
  ConsumerState<CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<CategoryEditorSheet> {
  late final TextEditingController _nameCtrl;
  late TransactionType _type;
  late String _iconName;
  late String _colorHex;
  late bool _isAntExpense;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _type = existing?.type ?? widget.initialType;
    _iconName = existing?.iconName ?? AppFormatters.availableIconNames.first;
    _colorHex = existing?.colorHex ?? AppFormatters.availableColorHexes.first;
    _isAntExpense = existing?.isAntExpense ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final bottomPadding = AppFormatters.sheetBottomPadding(context);
    final activeColor = AppFormatters.colorFromHex(_colorHex);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEditing ? 'Editar categoría' : 'Nueva categoría',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Gasto'),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Ingreso'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) {
                setState(() {
                  _type = selection.first;
                  if (_type == TransactionType.income) {
                    _isAntExpense = false;
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre de categoría',
                hintText: 'Ej. Salud, Mascotas, Freelance...',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_type == TransactionType.expense) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Marcar como gasto hormiga'),
                subtitle: const Text(
                  'Se incluirá en el Detector de Gastos Hormiga',
                ),
                value: _isAntExpense,
                onChanged: (value) => setState(() => _isAntExpense = value),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Color',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: AppFormatters.availableColorHexes.map((hex) {
                final color = AppFormatters.colorFromHex(hex);
                final selected = hex == _colorHex;
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _colorHex = hex),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              'Ícono',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AppFormatters.availableIconNames.map((iconName) {
                final selected = iconName == _iconName;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _iconName = iconName),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: selected
                          ? activeColor.withValues(alpha: 0.18)
                          : Theme.of(context).colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? activeColor : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      AppFormatters.iconFromName(iconName),
                      color: selected
                          ? activeColor
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.check_rounded),
              label: Text(isEditing ? 'Guardar cambios' : 'Crear categoría'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Ingresa un nombre para la categoría');
      return;
    }

    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final controller = ref.read(financeControllerProvider);
      if (widget.existing != null) {
        await controller.updateCategory(
          id: widget.existing!.id,
          name: name,
          type: _type,
          iconName: _iconName,
          colorHex: _colorHex,
          isAntExpense: _isAntExpense,
        );
      } else {
        await controller.addCategory(
          name: name,
          type: _type,
          iconName: _iconName,
          colorHex: _colorHex,
          isAntExpense: _isAntExpense,
        );
      }
      if (mounted) {
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.existing != null
                  ? 'Categoría actualizada'
                  : 'Categoría "$name" creada',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
