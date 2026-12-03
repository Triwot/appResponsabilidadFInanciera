import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/repositories/budget_repository.dart';
import '../../data/repositories/finance_providers.dart';
import '../../data/repositories/finance_repository.dart';
import '../../data/sync/sync_service.dart';
import '../auth/data/auth_service.dart';
import '../auth/presentation/login_screen.dart';
import '../dashboard/widgets/budget_progress_card.dart';
import 'widgets/category_editor_sheet.dart';

/// Pantalla integrada de Gestión de Categorías y Configuración (Ajustes).
class CategoriesSettingsScreen extends StatelessWidget {
  const CategoriesSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ajustes y Categorías'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.category_outlined), text: 'Categorías'),
              Tab(icon: Icon(Icons.settings_outlined), text: 'Configuración'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_CategoriesManagementTab(), _SettingsTab()],
        ),
      ),
    );
  }
}

class _CategoriesManagementTab extends ConsumerStatefulWidget {
  const _CategoriesManagementTab();

  @override
  ConsumerState<_CategoriesManagementTab> createState() =>
      _CategoriesManagementTabState();
}

class _CategoriesManagementTabState
    extends ConsumerState<_CategoriesManagementTab> {
  TransactionType _filterType = TransactionType.expense;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final subcategoriesAsync = ref.watch(subcategoriesProvider);

    return categoriesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error: $err')),
      data: (allCategories) {
        final allSubs = subcategoriesAsync.value ?? const <Subcategory>[];
        final categories = allCategories
            .where((c) => c.type == _filterType)
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<TransactionType>(
                    segments: const [
                      ButtonSegment(
                        value: TransactionType.expense,
                        label: Text('Gastos'),
                      ),
                      ButtonSegment(
                        value: TransactionType.income,
                        label: Text('Ingresos'),
                      ),
                    ],
                    selected: {_filterType},
                    onSelectionChanged: (sel) {
                      setState(() => _filterType = sel.first);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => showCategoryEditorSheet(
                    context,
                    initialType: _filterType,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nueva'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...categories.map((category) {
              final subs = allSubs
                  .where((s) => s.categoryId == category.id)
                  .toList();
              final color = AppFormatters.colorFromHex(category.colorHex);

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.16),
                    child: Icon(
                      AppFormatters.iconFromName(category.iconName),
                      color: color,
                    ),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          category.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (category.isAntExpense) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFFE11D48,
                            ).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Hormiga',
                            style: TextStyle(
                              color: Color(0xFFE11D48),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    '${subs.length} ${subs.length == 1 ? "subcategoría" : "subcategorías"}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        tooltip: 'Editar categoría',
                        onPressed: () =>
                            showCategoryEditorSheet(context, existing: category),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 19),
                        tooltip: 'Eliminar categoría',
                        onPressed: () => _confirmDeleteCategory(category),
                      ),
                    ],
                  ),
                  children: [
                    ...subs.map(
                      (sub) => ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.subdirectory_arrow_right,
                          size: 18,
                        ),
                        title: Text(sub.name),
                        subtitle: sub.isAntExpense
                            ? const Text(
                                'Gasto hormiga',
                                style: TextStyle(color: Color(0xFFE11D48)),
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () =>
                                  _showSubcategoryDialog(category, existing: sub),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () => _confirmDeleteSubcategory(sub),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: const Text('Agregar subcategoría'),
                          onPressed: () => _showSubcategoryDialog(category),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Future<void> _showSubcategoryDialog(
    Category category, {
    Subcategory? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var isAnt = existing?.isAntExpense ?? category.isAntExpense;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing != null
                ? 'Editar subcategoría'
                : 'Nueva subcategoría (${category.name})',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              if (category.type == TransactionType.expense) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gasto hormiga'),
                  value: isAnt,
                  onChanged: (v) => setDialogState(() => isAnt = v),
                ),
              ],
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
      ),
    );

    final cleanName = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (saved != true || cleanName.isEmpty || !mounted) return;

    final controller = ref.read(financeControllerProvider);
    if (existing != null) {
      await controller.updateSubcategory(
        id: existing.id,
        name: cleanName,
        isAntExpense: isAnt,
      );
    } else {
      await controller.addSubcategory(
        categoryId: category.id,
        name: cleanName,
        isAntExpense: isAnt,
      );
    }
  }

  Future<void> _confirmDeleteCategory(Category category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar categoría'),
        content: Text(
          '¿Eliminar "${category.name}" y sus subcategorías? Los movimientos históricos conservarán su referencia.',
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
      await ref.read(financeControllerProvider).deleteCategory(category.id);
    }
  }

  Future<void> _confirmDeleteSubcategory(Subcategory sub) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar subcategoría'),
        content: Text('¿Eliminar "${sub.name}"?'),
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
      await ref.read(financeControllerProvider).deleteSubcategory(sub.id);
    }
  }
}

class _SettingsTab extends ConsumerWidget {
  const _SettingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balancesAsync = ref.watch(accountBalancesProvider);
    final budgetAsync = ref.watch(budgetSettingsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final syncState = ref.watch(syncStateProvider);
    final authUser = ref.watch(authUserProvider);

    final budget = budgetAsync.value ?? const BudgetSettings();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (authUser != null) ...[
          Text(
            'Cuenta',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _AccountProfileCard(
            user: authUser,
            onSignOut: () => _confirmSignOut(context, ref, syncState),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          'Saldos iniciales de cuentas',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        balancesAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error cargando cuentas: $e'),
          data: (balances) => Column(
            children: balances.map((ab) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    ab.account.name.toLowerCase().contains('efectivo')
                        ? Icons.payments_outlined
                        : Icons.qr_code_2,
                  ),
                  title: Text(ab.account.name),
                  subtitle: Text(
                    'Inicial: ${AppFormatters.formatCurrency(ab.account.initialBalance)} · Actual: ${AppFormatters.formatCurrency(ab.balance)}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _editInitialBalance(context, ref, ab),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Presupuestos límite (Dashboard)',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.speed_outlined),
            title: const Text('Límite diario y mensual'),
            subtitle: Text(
              budget.hasAnyLimit
                  ? 'Diario: ${budget.dailyLimit != null ? AppFormatters.formatCurrency(budget.dailyLimit!) : "Sin límite"} · Mensual: ${budget.monthlyLimit != null ? AppFormatters.formatCurrency(budget.monthlyLimit!) : "Sin límite"}'
                  : 'Sin límites configurados',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => showBudgetLimitsDialog(context, ref, budget),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Apariencia',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto_outlined),
              label: Text('Sistema'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined),
              label: Text('Claro'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined),
              label: Text('Oscuro'),
            ),
          ],
          selected: {themeMode},
          onSelectionChanged: (sel) {
            ref.read(themeModeProvider.notifier).setThemeMode(sel.first);
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Sincronización y Nube',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      syncState.isConfigured
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        syncState.isConfigured
                            ? 'Supabase configurado'
                            : 'Modo Solo Local (sin llaves Supabase)',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Última sincronización: ${syncState.lastSyncAt != null ? AppFormatters.formatDateTimeShort(syncState.lastSyncAt!) : "Nunca"}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Cambios pendientes por subir: ${syncState.pendingCount}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (syncState.lastError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Último error: ${syncState.lastError}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: syncState.isSyncing
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final ok = await ref
                              .read(syncStateProvider.notifier)
                              .syncNow();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Sincronización completada'
                                    : (syncState.isConfigured
                                          ? 'No se pudo sincronizar ahora'
                                          : 'Modo Solo Local activo'),
                              ),
                            ),
                          );
                        },
                  icon: syncState.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  label: const Text('Sincronizar ahora'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editInitialBalance(
    BuildContext context,
    WidgetRef ref,
    AccountBalance item,
  ) async {
    final ctrl = TextEditingController(
      text: item.account.initialBalance.toStringAsFixed(2),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Saldo inicial · ${item.account.name}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: const InputDecoration(
            labelText: 'Monto inicial',
            prefixText: 'Bs. ',
          ),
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

    final parsed = double.tryParse(ctrl.text.replaceAll(',', '.').trim());
    ctrl.dispose();
    if (confirmed == true && parsed != null) {
      await ref
          .read(financeControllerProvider)
          .updateAccountInitialBalance(
            accountId: item.account.id,
            initialBalance: parsed,
          );
    }
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    WidgetRef ref,
    SyncState syncState,
  ) async {
    final hasPending = await ref.read(syncServiceProvider).hasPendingChanges();
    if (!context.mounted) return;

    final offlineWithPending = hasPending && !syncState.isOnline;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: Text(
          offlineWithPending
              ? 'Tienes cambios locales sin subir y estás sin conexión a internet. Si cierras sesión ahora, esos cambios pendientes se perderán.'
              : '¿Seguro que deseas cerrar sesión? Se sincronizarán tus cambios pendientes y se limpiarán los datos locales de este dispositivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await ref.read(authServiceProvider).signOut();
    if (!context.mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }
}

class _AccountProfileCard extends StatelessWidget {
  const _AccountProfileCard({required this.user, required this.onSignOut});

  final AuthUserInfo user;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final label = user.displayName ?? user.email;
    final initial = label.isNotEmpty ? label[0].toUpperCase() : 'U';
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: colorScheme.primaryContainer,
              backgroundImage: user.photoUrl != null
                  ? NetworkImage(user.photoUrl!)
                  : null,
              child: user.photoUrl == null
                  ? Text(
                      initial,
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName ?? 'Usuario',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (user.email.isNotEmpty)
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onSignOut,
              icon: Icon(Icons.logout, size: 18, color: colorScheme.error),
              label: Text(
                'Salir',
                style: TextStyle(color: colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
