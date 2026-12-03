import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/finance_providers.dart';
import '../../../data/repositories/loan_repository.dart';

/// Abre el modal para registrar un abono parcial o pago total a un préstamo.
Future<void> showRegisterPaymentSheet(
  BuildContext context,
  LoanWithDetails details,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => RegisterPaymentSheet(details: details),
  );
}

class RegisterPaymentSheet extends ConsumerStatefulWidget {
  const RegisterPaymentSheet({super.key, required this.details});

  final LoanWithDetails details;

  @override
  ConsumerState<RegisterPaymentSheet> createState() =>
      _RegisterPaymentSheetState();
}

class _RegisterPaymentSheetState extends ConsumerState<RegisterPaymentSheet> {
  final _amountCtrl = TextEditingController();
  late String _selectedAccountId;
  DateTime _paymentDate = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.details.loan.accountId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loan = widget.details.loan;
    final remaining = loan.remainingAmount;
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    if (accounts.isNotEmpty &&
        !accounts.any((a) => a.id == _selectedAccountId)) {
      _selectedAccountId = accounts.first.id;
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
              'Registrar pago · ${loan.personName}',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Saldo pendiente: ${AppFormatters.formatCurrency(remaining)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.done_all, size: 16),
                label: Text(
                  'Pago total (${AppFormatters.formatCurrency(remaining)})',
                ),
                onPressed: () {
                  setState(() {
                    _amountCtrl.text = remaining.toStringAsFixed(2);
                    _error = null;
                  });
                },
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'Monto recibido',
                prefixText: 'Bs. ',
                prefixStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
                hintText: '0.00',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Cuenta donde ingresa el dinero',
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
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  'Fecha: ${AppFormatters.formatShortDate(_paymentDate)}',
                ),
                onPressed: _pickDate,
              ),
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
              label: const Text('Confirmar pago'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _paymentDate = picked);
    }
  }

  Future<void> _submit() async {
    final remaining = widget.details.loan.remainingAmount;
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Ingresa un monto válido mayor a Bs. 0');
      return;
    }
    if (amount > remaining + 0.01) {
      setState(
        () => _error =
            'El abono no puede superar el saldo restante (${AppFormatters.formatCurrency(remaining)})',
      );
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final updated = await ref
          .read(loanControllerProvider)
          .registerPayment(
            loanId: widget.details.loan.id,
            amount: amount,
            accountId: _selectedAccountId,
            paymentDate: _paymentDate,
          );
      if (mounted) {
        navigator.pop();
        final label = updated.status == LoanStatus.paid
            ? 'Préstamo saldado por completo'
            : 'Abono registrado (${AppFormatters.formatCurrency(amount)})';
        messenger.showSnackBar(SnackBar(content: Text(label)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
