import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/repositories/finance_providers.dart';

/// Abre el modal de Transferencia / Cambio entre cuentas.
Future<void> showTransferSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppFormatters.sheetBottomPadding(ctx),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cambiar / Transferir',
              style: Theme.of(
                ctx,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const TransferForm(),
          ],
        ),
      ),
    ),
  );
}

/// Formulario reutilizable de transferencia (modal dedicado y pestaña "Cambio").
/// Mueve saldo entre cuentas sin contarse como gasto ni ingreso.
class TransferForm extends ConsumerStatefulWidget {
  const TransferForm({super.key, this.date});

  final DateTime? date;

  @override
  ConsumerState<TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends ConsumerState<TransferForm> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String? _fromAccountId;
  String? _toAccountId;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _initDefaults(List<Account> accounts) {
    if (_fromAccountId != null && _toAccountId != null) return;
    if (accounts.length < 2) return;
    // Por defecto: Banco / QR → Efectivo (resuelto dinámicamente por nombre)
    final banco = accounts.where(
      (a) =>
          a.name.toLowerCase().contains('banco') ||
          a.name.toLowerCase().contains('qr'),
    );
    _fromAccountId = banco.isNotEmpty ? banco.first.id : accounts.first.id;

    final efectivo = accounts.where(
      (a) =>
          a.id != _fromAccountId &&
          a.name.toLowerCase().contains('efectivo'),
    );
    _toAccountId = efectivo.isNotEmpty
        ? efectivo.first.id
        : accounts.firstWhere((a) => a.id != _fromAccountId).id;
  }

  void _swap() {
    setState(() {
      final tmp = _fromAccountId;
      _fromAccountId = _toAccountId;
      _toAccountId = tmp;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    _initDefaults(accounts);
    final colorScheme = Theme.of(context).colorScheme;

    if (accounts.length < 2) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('Necesitas al menos dos cuentas para transferir.'),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _AccountDropdown(
                label: 'Desde',
                accounts: accounts,
                value: _fromAccountId,
                onChanged: (v) => setState(() {
                  _fromAccountId = v;
                  _error = null;
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: IconButton.filledTonal(
                tooltip: 'Invertir dirección',
                icon: const Icon(Icons.swap_horiz),
                onPressed: _swap,
              ),
            ),
            Expanded(
              child: _AccountDropdown(
                label: 'Hacia',
                accounts: accounts,
                value: _toAccountId,
                onChanged: (v) => setState(() {
                  _toAccountId = v;
                  _error = null;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('transfer_amount_field'),
          controller: _amountCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            labelText: 'Monto a cambiar',
            prefixText: 'Bs. ',
            prefixStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
            hintText: '0.00',
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _noteCtrl,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nota (opcional)',
            hintText: 'Ej. Cambio con compañero',
            prefixIcon: Icon(Icons.notes_outlined),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'No se cuenta como gasto ni ingreso: solo mueve saldo entre tus cuentas.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: TextStyle(
              color: colorScheme.error,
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
              : const Icon(Icons.swap_horiz),
          label: const Text('Guardar cambio'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '.').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Ingresa un monto mayor a Bs. 0');
      return;
    }
    if (_fromAccountId == null || _toAccountId == null) {
      setState(() => _error = 'Selecciona las cuentas de origen y destino');
      return;
    }
    if (_fromAccountId == _toAccountId) {
      setState(() => _error = 'La cuenta de origen y destino deben ser distintas');
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref
          .read(financeControllerProvider)
          .addTransfer(
            fromAccountId: _fromAccountId!,
            toAccountId: _toAccountId!,
            amount: amount,
            note: _noteCtrl.text,
            date: widget.date,
          );
      if (mounted) {
        navigator.pop();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Cambio registrado (${AppFormatters.formatCurrency(amount)})',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _AccountDropdown extends StatelessWidget {
  const _AccountDropdown({
    required this.label,
    required this.accounts,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<Account> accounts;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey('transfer_${label}_$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: accounts
          .map(
            (a) => DropdownMenuItem(
              value: a.id,
              child: Text(a.name, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}
