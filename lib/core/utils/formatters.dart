import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/db_constants.dart';

/// Utilidades compartidas de formato de moneda (Bs.), fechas y estilos de categoría.
abstract final class AppFormatters {
  /// Padding inferior seguro para Modal Bottom Sheets en modo Edge-to-Edge
  /// (barra de navegación de 3 botones + teclado virtual).
  static double sheetBottomPadding(BuildContext context) {
    final media = MediaQuery.of(context);
    return math.max(media.viewInsets.bottom, media.viewPadding.bottom) + 16;
  }
  static final NumberFormat _amountFormat = NumberFormat('#,##0.00', 'en_US');
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  /// Formatea un monto numérico en Bolivianos, por ejemplo `Bs. 1,250.50`.
  static String formatCurrency(double amount, {bool showSign = false}) {
    final absFormatted = _amountFormat.format(amount.abs());
    if (amount < 0) {
      return '-${DbConstants.currencySymbol} $absFormatted';
    }
    if (showSign && amount > 0) {
      return '+${DbConstants.currencySymbol} $absFormatted';
    }
    return '${DbConstants.currencySymbol} $absFormatted';
  }

  /// Formatea una fecha de forma compacta y amigable (`Hoy · 14:30`, `Ayer`, `01/12/2026`).
  static String formatRelativeDate(DateTime date, {DateTime? now}) {
    final local = date.toLocal();
    final ref = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ref.year, ref.month, ref.day);
    final targetDay = DateTime(local.year, local.month, local.day);
    final diff = today.difference(targetDay).inDays;

    if (diff == 0) return 'Hoy · ${_timeFormat.format(local)}';
    if (diff == 1) return 'Ayer · ${_timeFormat.format(local)}';
    return _dateFormat.format(local);
  }

  static String formatShortDate(DateTime date) =>
      _dateFormat.format(date.toLocal());

  static String formatDateTimeShort(DateTime date) {
    final local = date.toLocal();
    return '${_dateFormat.format(local)} ${_timeFormat.format(local)}';
  }

  static List<String> get availableIconNames => _iconMap.keys.toList();

  static const List<String> availableColorHexes = [
    '#2563EB',
    '#EA580C',
    '#9333EA',
    '#E11D48',
    '#16A34A',
    '#0D9488',
    '#0284C7',
    '#D97706',
    '#65A30D',
    '#64748B',
    '#DB2777',
    '#4F46E5',
  ];

  /// Convierte un DateTime a formato ISO-8601 UTC consistente para SQLite y Supabase.
  static String toUtcIso(DateTime dateTime) =>
      dateTime.toUtc().toIso8601String();

  /// Parsea una fecha ISO-8601 y la devuelve en zona horaria local.
  static DateTime parseIsoLocal(String isoString) =>
      DateTime.parse(isoString).toLocal();

  /// Resuelve un nombre de ícono guardado en BD a su [IconData] de Material.
  static IconData iconFromName(String iconName) {
    return _iconMap[iconName] ?? Icons.category_outlined;
  }

  /// Resuelve un string hexadecimal `#RRGGBB` a [Color].
  static Color colorFromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return const Color(0xFF0F766E);
  }

  static const Map<String, IconData> _iconMap = {
    'directions_bus': Icons.directions_bus,
    'restaurant': Icons.restaurant,
    'celebration': Icons.celebration,
    'bug_report': Icons.bug_report,
    'receipt_long': Icons.receipt_long,
    'payments': Icons.payments,
    'school': Icons.school,
    'laptop_mac': Icons.laptop_mac,
    'savings': Icons.savings,
    'shopping_bag': Icons.shopping_bag,
    'local_cafe': Icons.local_cafe,
    'home': Icons.home,
    'medical_services': Icons.medical_services,
    'sports_esports': Icons.sports_esports,
    'flight': Icons.flight,
    'attach_money': Icons.attach_money,
  };
}
