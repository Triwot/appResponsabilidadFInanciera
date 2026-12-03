import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Configuración de entorno para Supabase y modo "Solo local".
///
/// Las credenciales se inyectan en tiempo de compilación/ejecución mediante:
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
/// Si están vacías o inválidas, la aplicación opera 100% offline en SQLite.
abstract final class EnvConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  static bool _supabaseInitialized = false;

  /// Indica si existe un Client ID web configurado para Google Sign-In nativo.
  static bool get hasGoogleClientId => googleWebClientId.trim().isNotEmpty;

  /// Indica si existen credenciales válidas configuradas.
  static bool get hasCredentials {
    final url = supabaseUrl.trim();
    final key = supabaseAnonKey.trim();
    if (url.isEmpty || key.isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null && (uri.isScheme('https') || uri.isScheme('http'));
  }

  /// Indica si el cliente de Supabase fue inicializado correctamente.
  static bool get isSupabaseReady => _supabaseInitialized;

  /// Inicializa Supabase de forma segura solo si hay credenciales válidas.
  /// Nunca lanza excepción para garantizar arranque offline sin bloqueos.
  static Future<bool> initializeSupabaseIfConfigured() async {
    if (_supabaseInitialized) return true;
    if (!hasCredentials) {
      debugPrint(
        '[EnvConfig] Sin credenciales de Supabase. Iniciando en modo Solo Local.',
      );
      return false;
    }

    try {
      await Supabase.initialize(
        url: supabaseUrl.trim(),
        publishableKey: supabaseAnonKey.trim(),
      );
      _supabaseInitialized = true;
      return true;
    } catch (e, st) {
      debugPrint('[EnvConfig] Error inicializando Supabase: $e\n$st');
      _supabaseInitialized = false;
      return false;
    }
  }
}
