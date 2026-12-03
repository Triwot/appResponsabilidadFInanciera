import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_responsabilidad_financiera/core/theme/app_theme.dart';
import 'package:app_responsabilidad_financiera/core/widgets/app_logo.dart';
import 'package:app_responsabilidad_financiera/data/local/app_database.dart';
import 'package:app_responsabilidad_financiera/data/sync/sync_service.dart';
import 'package:app_responsabilidad_financiera/features/auth/presentation/login_screen.dart';
import 'package:app_responsabilidad_financiera/features/splash/splash_screen.dart';

class _OfflineFakeConnectivity implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.none,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'AppLogo selecciona asset claro/oscuro según Brightness del tema',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.light,
          home: const Scaffold(body: AppLogo(size: 80)),
        ),
      );
      await tester.pumpAndSettle();
      var img = tester.widget<Image>(find.byType(Image));
      expect((img.image as AssetImage).assetName, AppLogo.lightAsset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: AppLogo(size: 80)),
        ),
      );
      await tester.pumpAndSettle();
      img = tester.widget<Image>(find.byType(Image));
      expect((img.image as AssetImage).assetName, AppLogo.darkAsset);
    },
  );

  testWidgets('SplashScreen muestra AppLogo, "by Triwot" y navega a HomeShell', (
    WidgetTester tester,
  ) async {
    late AppDatabase testDb;
    late SyncService testSyncService;

    await tester.runAsync(() async {
      testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      await testDb.database;
      testSyncService = SyncService(
        database: testDb,
        connectivity: _OfflineFakeConnectivity(),
        isRemoteConfigured: () => false,
      );
      await testSyncService.initialize();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          syncServiceProvider.overrideWithValue(testSyncService),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SplashScreen(displayDuration: Duration(milliseconds: 200)),
        ),
      ),
    );

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('by Triwot'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('by Triwot'), findsNothing);
    expect(find.byIcon(Icons.add), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await testSyncService.dispose();
      await testDb.close();
    });
  });

  testWidgets('LoginScreen muestra botón de Google y acceso por correo', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.text('Usar correo y contraseña'), findsOneWidget);
    expect(find.text('by Triwot'), findsOneWidget);

    await tester.tap(find.text('Usar correo y contraseña'));
    await tester.pumpAndSettle();

    expect(find.text('Entrar con correo'), findsOneWidget);
  });
}
