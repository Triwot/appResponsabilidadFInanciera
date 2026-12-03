import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/finance_providers.dart';

/// Abre el modal para registrar un nuevo préstamo de dinero.
Future<void> showNewLoanSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const NewLoanSheet(),
  );
}

class NewLoanSheet extends ConsumerStatefulWidget {
  const NewLoanSheet({super.key});

  @override
  ConsumerState<NewLoanSheet> createState() => _NewLoanSheetState();
}

class _NewLoanSheetState extends ConsumerState<NewLoanSheet> {
  final _personCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  String? _selectedAccountId;
  DateTime _loanDate = DateTime.now();
  DateTime? _dueDate;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _personCtrl.dispose();
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    if (_selectedAccountId == null && accounts.isNotEmpty) {
      final efectivo = accounts.where(
        (a) => a.name.toLowerCase().contains('efectivo'),
      );
      _selectedAccountId = efectivo.isNotEmpty
          ? efectivo.first.id
          : accounts.first.id;
    }

    final bottomPadding = AppFormatters.sheetBottomPadding(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nuevo préstamo',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _personCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Persona',
                hintText: 'Ej. Carlos, María...',
                prefixIcon: Icon(Icons.person_outline),
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'Monto prestado',
                prefixText: 'Bs. ',
                prefixStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
                hintText: '0.00',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 12),
            Text(
              'Cuenta de origen (descuenta del saldo)',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: accounts.map((account) {
                return ChoiceChip(
                  avatar: Icon(
                    account.name.toLowerCase().contains('efectivo')
                        ? Icons.payments_outlined
                        : Icons.qr_code_2,
                    size: 16,
                  ),
                  label: Text(account.name),
                  selected: account.id == _selectedAccountId,
                  onSelected: (_) => setState(() {
                    _selectedAccountId = account.id;
                    _error = null;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Motivo (opcional)',
                hintText: 'Ej. Almuerzo, pasajes, emergencia...',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text('Préstamo: ${_formatDay(_loanDate)}'),
                  onPressed: _pickLoanDate,
                ),
                InputChip(
                  avatar: const Icon(Icons.event_available_outlined, size: 16),
                  label: Text(
                    _dueDate == null
                        ? 'Cobro: Opcional'
                        : 'Cobro: ${AppFormatters.formatShortDate(_dueDate!)}',
                  ),
                  onPressed: _pickDueDate,
                  onDeleted: _dueDate == null
                      ? null
                      : () => setState(() => _dueDate = null),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Guardar préstamo'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  String _formatDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final chosen = DateTime(date.year, date.month, date.day);
    if (today == chosen) return 'Hoy';
    return AppFormatters.formatShortDate(date);
  }

  Future<void> _pickLoanDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _loanDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _loanDate = picked);
    }
  }

  Future<void> _pickDueDate() async {
    final base = _dueDate ?? _loanDate.add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _submit() async {
    final person = _personCtrl.text.trim();
    if (person.isEmpty) {
      setState(() => _error = 'Ingresa el nombre de la persona');
      return;
    }

    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Ingresa un monto válido mayor a Bs. 0');
      return;
    }

    if (_selectedAccountId == null) {
      setState(() => _error = 'Selecciona la cuenta de origen');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(loanControllerProvider)
          .createLoan(
            personName: person,
            totalAmount: amount,
            accountId: _selectedAccountId!,
            reason: _reasonCtrl.text,
            loanDate: _loanDate,
            dueDate: _dueDate,
          );
      if (mounted) {
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Préstamo a $person registrado (${AppFormatters.formatCurrency(amount)})',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
