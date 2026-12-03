import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env_config.dart';
import '../../../data/local/app_database.dart';
import '../../../data/repositories/finance_providers.dart';
import '../../../data/sync/sync_service.dart';

/// Información básica del usuario autenticado para mostrar en UI.
class AuthUserInfo {
  const AuthUserInfo({
    required this.id,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  final String id;
  final String email;
  final String? displayName;
  final String? photoUrl;

  factory AuthUserInfo.fromSupabaseUser(User user) {
    final meta = user.userMetadata;
    final rawName =
        (meta?['full_name'] as String?) ?? (meta?['name'] as String?);
    final rawPhoto =
        (meta?['avatar_url'] as String?) ?? (meta?['picture'] as String?);
    return AuthUserInfo(
      id: user.id,
      email: user.email ?? '',
      displayName: (rawName != null && rawName.trim().isNotEmpty)
          ? rawName.trim()
          : null,
      photoUrl: (rawPhoto != null && rawPhoto.trim().isNotEmpty)
          ? rawPhoto.trim()
          : null,
    );
  }
}

/// Servicio de autenticación (Google Sign-In nativo + Correo/Contraseña en Supabase).
class AuthService {
  AuthService({
    required this._ref,
    required this._database,
    required this._syncService,
  });

  final Ref _ref;
  final AppDatabase _database;
  final SyncService _syncService;

  static bool _googleInitialized = false;
  static Future<void>? _googleInitFuture;

  bool get isAuthRequired => EnvConfig.isSupabaseReady;

  bool get hasActiveSession =>
      isAuthRequired && Supabase.instance.client.auth.currentSession != null;

  AuthUserInfo? get currentUser {
    if (!isAuthRequired) return null;
    final user = Supabase.instance.client.auth.currentUser;
    return user == null ? null : AuthUserInfo.fromSupabaseUser(user);
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    final inFlight = _googleInitFuture;
    if (inFlight != null) {
      await inFlight;
      return;
    }

    final webClientId = EnvConfig.googleWebClientId.trim();
    final future = GoogleSignIn.instance.initialize(
      serverClientId: webClientId.isEmpty ? null : webClientId,
    );
    _googleInitFuture = future;
    try {
      await future;
      _googleInitialized = true;
    } finally {
      _googleInitFuture = null;
    }
  }

  /// Inicia sesión nativo con Google y autentica en Supabase con el idToken.
  Future<AuthUserInfo> signInWithGoogle() async {
    if (!isAuthRequired) {
      throw StateError('Supabase no está configurado en este entorno.');
    }

    await _ensureGoogleInitialized();
    final googleAccount = await GoogleSignIn.instance.authenticate();
    final idToken = googleAccount.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException(
        'No se recibió el idToken de Google. Verifica GOOGLE_WEB_CLIENT_ID.',
      );
    }

    final response = await Supabase.instance.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('No se pudo completar el inicio con Google.');
    }

    await _hydrateLocalData();
    return AuthUserInfo.fromSupabaseUser(user);
  }

  /// Inicia sesión con correo electrónico y contraseña.
  Future<AuthUserInfo> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!isAuthRequired) {
      throw StateError('Supabase no está configurado en este entorno.');
    }

    final response = await Supabase.instance.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw const AuthException('Credenciales inválidas.');
    }

    await _hydrateLocalData();
    return AuthUserInfo.fromSupabaseUser(user);
  }

  /// Registra una cuenta nueva con correo y contraseña.
  /// Devuelve `null` si el proyecto requiere confirmar el correo antes de iniciar sesión.
  Future<AuthUserInfo?> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    if (!isAuthRequired) {
      throw StateError('Supabase no está configurado en este entorno.');
    }

    final cleanName = fullName?.trim();
    final response = await Supabase.instance.client.auth.signUp(
      email: email.trim(),
      password: password,
      data: (cleanName != null && cleanName.isNotEmpty)
          ? {'full_name': cleanName}
          : null,
    );

    if (response.session != null) {
      await _hydrateLocalData();
      final user =
          response.user ?? Supabase.instance.client.auth.currentUser;
      if (user != null) {
        return AuthUserInfo.fromSupabaseUser(user);
      }
    }
    return null;
  }

  /// Descarga los datos del usuario desde Supabase en orden topológico de FKs.
  Future<void> _hydrateLocalData() async {
    await _syncService.syncNow();
    _invalidateAllDataProviders();
  }

  /// Cierra sesión de forma segura:
  /// 1. Sincroniza cambios pendientes si hay conexión.
  /// 2. Cierra sesión en GoogleSignIn y Supabase Auth.
  /// 3. Vacía las 7 tablas locales de SQLite en orden inverso de FKs.
  /// 4. Invalida todos los providers de Riverpod.
  Future<void> signOut() async {
    if (isAuthRequired) {
      try {
        await _syncService.syncNow();
      } catch (e) {
        debugPrint('[AuthService] Sync previo al cierre omitido: $e');
      }

      try {
        if (_googleInitialized) {
          await GoogleSignIn.instance.signOut();
        }
      } catch (e) {
        debugPrint('[AuthService] Error al cerrar GoogleSignIn: $e');
      }

      await Supabase.instance.client.auth.signOut();
    }

    await _syncService.resetSyncMetadata();
    await _database.clearAllUserData();
    _invalidateAllDataProviders();
  }

  void _invalidateAllDataProviders() {
    _ref.read(dataRevisionProvider.notifier).bump();
    _ref.invalidate(accountsProvider);
    _ref.invalidate(accountBalancesProvider);
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(subcategoriesProvider);
    _ref.invalidate(dashboardSnapshotProvider);
    _ref.invalidate(loansListProvider);
    _ref.invalidate(periodReportProvider);
    _ref.invalidate(authUserProvider);
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(
    ref: ref,
    database: ref.watch(appDatabaseProvider),
    syncService: ref.watch(syncServiceProvider),
  );
});

final authUserProvider = Provider<AuthUserInfo?>((ref) {
  return ref.watch(authServiceProvider).currentUser;
});
