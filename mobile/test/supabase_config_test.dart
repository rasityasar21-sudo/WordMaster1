import 'package:flutter_test/flutter_test.dart';
import 'package:wordmaster/core/supabase_config.dart';

void main() {
  test('Supabase configuration is disabled when credentials are absent', () {
    const config = SupabaseConfig(url: '', publishableKey: '');

    expect(config.isConfigured, isFalse);
  });

  test('Supabase configuration requires an HTTPS project URL and key', () {
    const valid = SupabaseConfig(
      url: 'https://project-ref.supabase.co',
      publishableKey: 'public-key',
    );
    const insecure = SupabaseConfig(
      url: 'http://project-ref.supabase.co',
      publishableKey: 'public-key',
    );
    const missingKey = SupabaseConfig(
      url: 'https://project-ref.supabase.co',
      publishableKey: '',
    );

    expect(valid.isConfigured, isTrue);
    expect(insecure.isConfigured, isFalse);
    expect(missingKey.isConfigured, isFalse);
  });
}
