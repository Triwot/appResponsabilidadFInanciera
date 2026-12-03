import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../sync/sync_service.dart';
import 'budget_repository.dart';
import 'finance_repository.dart';
import 'loan_repository.dart';
import 'reports_repository.dart';

/// Proveedor del repositorio financiero principal.
final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return FinanceRepository(db);
});

/// Proveedor del repositorio de préstamos.
final loanRepositoryProvider = Provider<LoanRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return LoanRepository(db);
});

/// Proveedor del repositorio de reportes y analítica.
final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ReportsRepository(db);
});

/// Proveedor del repositorio de presupuestos.
final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository();
});

/// Contador interno de mutaciones locales para refrescar lecturas al instante.
class _DataRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final dataRevisionProvider = NotifierProvider<_DataRevisionNotifier, int>(
  _DataRevisionNotifier.new,
);

/// Snapshot reactivo del Dashboard; se actualiza al guardar o al terminar un sync remoto.
final dashboardSnapshotProvider = FutureProvider<DashboardSnapshot>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(financeRepositoryProvider).getDashboardSnapshot();
});

/// Lista reactiva de cuentas activas.
final accountsProvider = FutureProvider<List<Account>>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(financeRepositoryProvider).getAccounts();
});

/// Lista reactiva de categorías activas.
final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(financeRepositoryProvider).getCategories();
});

/// Lista reactiva de subcategorías activas.
final subcategoriesProvider = FutureProvider<List<Subcategory>>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(financeRepositoryProvider).getSubcategories();
});

/// Lista reactiva de préstamos con su historial de abonos.
final loansListProvider = FutureProvider<List<LoanWithDetails>>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(loanRepositoryProvider).getLoansWithPayments();
});

/// Saldos calculados actuales de todas las cuentas.
final accountBalancesProvider = FutureProvider<List<AccountBalance>>((ref) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref.watch(financeRepositoryProvider).getAccountBalances();
});

/// Clave inmutable de filtro para consultar reportes reactivos por período.
typedef ReportFilterKey = ({ReportPeriod period, DateTime anchorDate});

/// Reporte reactivo por período y fecha ancla.
final periodReportProvider = FutureProvider.family<PeriodReport, ReportFilterKey>((
  ref,
  key,
) async {
  ref.watch(dataRevisionProvider);
  ref.watch(syncStateProvider.select((s) => s.lastSyncAt));
  return ref
      .watch(reportsRepositoryProvider)
      .getPeriodReport(period: key.period, anchorDate: key.anchorDate);
});

/// Estado reactivo de los presupuestos diario y mensual.
class BudgetSettingsNotifier extends AsyncNotifier<BudgetSettings> {
  @override
  Future<BudgetSettings> build() {
    return ref.watch(budgetRepositoryProvider).load();
  }

  Future<void> updateLimits({double? dailyLimit, double? monthlyLimit}) async {
    final saved = await ref
        .read(budgetRepositoryProvider)
        .save(dailyLimit: dailyLimit, monthlyLimit: monthlyLimit);
    state = AsyncData(saved);
  }
}

final budgetSettingsProvider =
    AsyncNotifierProvider<BudgetSettingsNotifier, BudgetSettings>(
      BudgetSettingsNotifier.new,
    );

Future<void> _notifyMutationAndSync(Ref ref) async {
  ref.read(dataRevisionProvider.notifier).bump();
  await ref.read(syncStateProvider.notifier).refreshPendingCount();
  ref.read(syncServiceProvider).syncInBackground();
}

/// Acciones de escritura optimizadas para UI instantánea + sincronización en background.
class FinanceController {
  FinanceController(this._ref);

  final Ref _ref;

  Future<TransactionModel> addTransaction({
    required TransactionType type,
    required double amount,
    required String categoryId,
    String? subcategoryId,
    required String accountId,
    String? note,
    DateTime? date,
  }) async {
    final created = await _ref
        .read(financeRepositoryProvider)
        .createTransaction(
          type: type,
          amount: amount,
          categoryId: categoryId,
          subcategoryId: subcategoryId,
          accountId: accountId,
          note: note,
          date: date,
        );
    await _notifyMutationAndSync(_ref);
    return created;
  }

  Future<void> deleteTransaction(String transactionId) async {
    await _ref
        .read(financeRepositoryProvider)
        .softDeleteTransaction(transactionId);
    await _notifyMutationAndSync(_ref);
  }

  Future<Transfer> addTransfer({
    required String fromAccountId,
    required String toAccountId,
    required double amount,
    String? note,
    DateTime? date,
  }) async {
    final created = await _ref
        .read(financeRepositoryProvider)
        .createTransfer(
          fromAccountId: fromAccountId,
          toAccountId: toAccountId,
          amount: amount,
          note: note,
          date: date,
        );
    await _notifyMutationAndSync(_ref);
    return created;
  }

  Future<void> deleteTransfer(String transferId) async {
    await _ref.read(financeRepositoryProvider).softDeleteTransfer(transferId);
    await _notifyMutationAndSync(_ref);
  }

  Future<Subcategory> addSubcategory({
    required String categoryId,
    required String name,
    bool isAntExpense = false,
  }) async {
    final created = await _ref
        .read(financeRepositoryProvider)
        .createSubcategory(
          categoryId: categoryId,
          name: name,
          isAntExpense: isAntExpense,
        );
    await _notifyMutationAndSync(_ref);
    return created;
  }

  Future<void> updateSubcategory({
    required String id,
    required String name,
    required bool isAntExpense,
  }) async {
    await _ref
        .read(financeRepositoryProvider)
        .updateSubcategory(id: id, name: name, isAntExpense: isAntExpense);
    await _notifyMutationAndSync(_ref);
  }

  Future<void> deleteSubcategory(String subcategoryId) async {
    await _ref
        .read(financeRepositoryProvider)
        .softDeleteSubcategory(subcategoryId);
    await _notifyMutationAndSync(_ref);
  }

  Future<Category> addCategory({
    required String name,
    required TransactionType type,
    required String iconName,
    required String colorHex,
    bool isAntExpense = false,
  }) async {
    final created = await _ref
        .read(financeRepositoryProvider)
        .createCategory(
          name: name,
          type: type,
          iconName: iconName,
          colorHex: colorHex,
          isAntExpense: isAntExpense,
        );
    await _notifyMutationAndSync(_ref);
    return created;
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required TransactionType type,
    required String iconName,
    required String colorHex,
    required bool isAntExpense,
  }) async {
    await _ref
        .read(financeRepositoryProvider)
        .updateCategory(
          id: id,
          name: name,
          type: type,
          iconName: iconName,
          colorHex: colorHex,
          isAntExpense: isAntExpense,
        );
    await _notifyMutationAndSync(_ref);
  }

  Future<void> deleteCategory(String categoryId) async {
    await _ref.read(financeRepositoryProvider).softDeleteCategory(categoryId);
    await _notifyMutationAndSync(_ref);
  }

  Future<void> updateAccountInitialBalance({
    required String accountId,
    required double initialBalance,
  }) async {
    await _ref
        .read(financeRepositoryProvider)
        .updateAccountInitialBalance(
          accountId: accountId,
          initialBalance: initialBalance,
        );
    await _notifyMutationAndSync(_ref);
  }
}

final financeControllerProvider = Provider<FinanceController>((ref) {
  return FinanceController(ref);
});

/// Acciones de escritura para préstamos y abonos con refresco inmediato y sync.
class LoanController {
  LoanController(this._ref);

  final Ref _ref;

  Future<Loan> createLoan({
    required String personName,
    required double totalAmount,
    required String accountId,
    String? reason,
    DateTime? loanDate,
    DateTime? dueDate,
  }) async {
    final created = await _ref
        .read(loanRepositoryProvider)
        .createLoan(
          personName: personName,
          totalAmount: totalAmount,
          accountId: accountId,
          reason: reason,
          loanDate: loanDate,
          dueDate: dueDate,
        );
    await _notifyMutationAndSync(_ref);
    return created;
  }

  Future<Loan> registerPayment({
    required String loanId,
    required double amount,
    required String accountId,
    DateTime? paymentDate,
  }) async {
    final updated = await _ref
        .read(loanRepositoryProvider)
        .registerPayment(
          loanId: loanId,
          amount: amount,
          accountId: accountId,
          paymentDate: paymentDate,
        );
    await _notifyMutationAndSync(_ref);
    return updated;
  }

  Future<void> deleteLoan(String loanId) async {
    await _ref.read(loanRepositoryProvider).softDeleteLoan(loanId);
    await _notifyMutationAndSync(_ref);
  }
}

final loanControllerProvider = Provider<LoanController>((ref) {
  return LoanController(ref);
});
