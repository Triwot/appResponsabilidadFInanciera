/// Constantes globales de base de datos, moneda y preferencias locales.
abstract final class DbConstants {
  static const String databaseName = 'responsabilidad_financiera.db';
  static const int databaseVersion = 2;

  static const String currencySymbol = 'Bs.';
  static const String defaultLocale = 'es_BO';

  // Tablas
  static const String tableAccounts = 'accounts';
  static const String tableCategories = 'categories';
  static const String tableSubcategories = 'subcategories';
  static const String tableTransactions = 'transactions';
  static const String tableLoans = 'loans';
  static const String tableLoanPayments = 'loan_payments';
  static const String tableTransfers = 'transfers';

  /// Orden estricto de sincronización respetando dependencias de llaves foráneas.
  static const List<String> syncTableOrder = [
    tableAccounts,
    tableCategories,
    tableSubcategories,
    tableTransactions,
    tableLoans,
    tableLoanPayments,
    tableTransfers,
  ];

  // Columnas comunes de sincronización
  static const String colId = 'id';
  static const String colSyncStatus = 'sync_status';
  static const String colUpdatedAt = 'updated_at';

  // Valores de sync_status
  static const String syncPending = 'pending';
  static const String syncSynced = 'synced';
  static const String syncDeleted = 'deleted';

  // Claves de SharedPreferences
  static const String prefLastSyncAt = 'last_sync_at';
  static const String prefDailyBudget = 'daily_budget_limit';
  static const String prefMonthlyBudget = 'monthly_budget_limit';
  static const String prefThemeMode = 'theme_mode';
}
