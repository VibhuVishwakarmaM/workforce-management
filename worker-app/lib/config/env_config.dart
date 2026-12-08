/// Compile-time environment configuration loaded via `--dart-define`
/// or `--dart-define-from-file=.env`.
///
/// Never hardcode credentials or include `SUPABASE_SERVICE_ROLE_KEY` here.
abstract final class EnvConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  /// Returns true when public Supabase client credentials are provided.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
