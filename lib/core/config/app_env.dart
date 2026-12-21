class AppEnv {
  AppEnv._();

  static const bool useSupabase = bool.fromEnvironment('USE_SUPABASE');
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static bool get hasValidSupabaseConfig =>
      useSupabase && supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
