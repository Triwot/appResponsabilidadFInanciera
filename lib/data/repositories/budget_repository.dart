import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/db_constants.dart';

/// Límites opcionales de presupuesto diario y mensual en Bolivianos.
class BudgetSettings {
  const BudgetSettings({this.dailyLimit, this.monthlyLimit});

  final double? dailyLimit;
  final double? monthlyLimit;

  bool get hasAnyLimit =>
      (dailyLimit != null && dailyLimit! > 0) ||
      (monthlyLimit != null && monthlyLimit! > 0);
}

/// Persistencia local de presupuestos opcionales en [SharedPreferences].
class BudgetRepository {
  BudgetRepository({Future<SharedPreferences> Function()? prefsLoader})
    : _prefsLoader = prefsLoader ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefsLoader;

  Future<BudgetSettings> load() async {
    final prefs = await _prefsLoader();
    final daily = prefs.getDouble(DbConstants.prefDailyBudget);
    final monthly = prefs.getDouble(DbConstants.prefMonthlyBudget);
    return BudgetSettings(
      dailyLimit: (daily != null && daily > 0) ? daily : null,
      monthlyLimit: (monthly != null && monthly > 0) ? monthly : null,
    );
  }

  Future<BudgetSettings> save({
    double? dailyLimit,
    double? monthlyLimit,
  }) async {
    final prefs = await _prefsLoader();
    await _saveOrRemove(prefs, DbConstants.prefDailyBudget, dailyLimit);
    await _saveOrRemove(prefs, DbConstants.prefMonthlyBudget, monthlyLimit);
    return BudgetSettings(
      dailyLimit: (dailyLimit != null && dailyLimit > 0) ? dailyLimit : null,
      monthlyLimit:
          (monthlyLimit != null && monthlyLimit > 0) ? monthlyLimit : null,
    );
  }

  Future<void> _saveOrRemove(
    SharedPreferences prefs,
    String key,
    double? value,
  ) async {
    if (value == null || value <= 0) {
      await prefs.remove(key);
    } else {
      await prefs.setDouble(key, value);
    }
  }
}
