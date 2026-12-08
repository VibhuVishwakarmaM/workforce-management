import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:worker_app/config/env_config.dart';

/// Coordinates Supabase SDK initialization without executing queries on startup.
abstract final class SupabaseService {
  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  /// Initializes Supabase only when `SUPABASE_URL` and `SUPABASE_ANON_KEY`
  /// are provided via compile-time environment defines.
  static Future<void> initializeIfConfigured() async {
    if (_initialized || !EnvConfig.isSupabaseConfigured) {
      return;
    }

    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      publishableKey: EnvConfig.supabaseAnonKey,
    );
    _initialized = true;
  }
}

/// Exposes the initialized [SupabaseClient] once backend integration begins.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  if (!SupabaseService.isInitialized) {
    throw StateError(
      'Supabase is not initialized. Provide SUPABASE_URL and SUPABASE_ANON_KEY '
      'via --dart-define-from-file=.env.',
    );
  }
  return Supabase.instance.client;
});
