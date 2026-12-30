/// Build-time Supabase configuration.
///
/// Supply values with --dart-define. Never commit service-role keys.
/// The publishable key is designed for client apps; database access must still
/// be protected by Row Level Security policies.
class SupabaseConfig {
  const SupabaseConfig({
    required this.url,
    required this.publishableKey,
  });

  final String url;
  final String publishableKey;

  bool get isConfigured =>
      url.startsWith('https://') && publishableKey.isNotEmpty;

  factory SupabaseConfig.fromEnvironment() => const SupabaseConfig(
        url: String.fromEnvironment('SUPABASE_URL'),
        publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      );
}
