import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/env_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'data/local/app_database.dart';
import 'features/categories/categories_settings_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/loans/loans_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/transactions/quick_transaction_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.initializeSupabaseIfConfigured();
  await AppDatabase.instance.database;

  runApp(const ProviderScope(child: AppResponsabilidadFinanciera()));
}

class AppResponsabilidadFinanciera extends ConsumerWidget {
  const AppResponsabilidadFinanciera({super.key, this.skipSplash = false});

  final bool skipSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Responsabilidad Financiera',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: skipSplash ? const HomeShell() : const SplashScreen(),
    );
  }
}

/// Contenedor principal de navegación entre los 4 módulos de la aplicación.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  void _selectTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(
        onNavigateToLoans: () => _selectTab(1),
        onNavigateToReports: () => _selectTab(2),
      ),
      const LoansScreen(),
      const ReportsScreen(),
      const CategoriesSettingsScreen(),
    ];

    return Scaffold(
      body: pages[_currentIndex],
      floatingActionButton: FloatingActionButton(
        onPressed: () => showQuickTransactionSheet(context),
        tooltip: 'Registro rápido',
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.handshake_outlined),
            selectedIcon: Icon(Icons.handshake),
            label: 'Préstamos',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Reportes',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
