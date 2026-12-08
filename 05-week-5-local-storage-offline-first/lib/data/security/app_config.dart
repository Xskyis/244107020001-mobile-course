/// Konfigurasi aplikasi eksplisit berbasis `--dart-define` (non-secret).
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://jsonplaceholder.typicode.com',
  );

  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-flash-lite-latest',
  );

  static const bool enableBetaDiagnostics = bool.fromEnvironment(
    'ENABLE_BETA_DIAGNOSTICS',
    defaultValue: false,
  );

  /// Hanya untuk pengembangan lokal bila dikirim eksplisit via `--dart-define`.
  /// Pada build rilis, nilai ini harus kosong dan kunci disimpan di SecureStorage.
  static const String geminiDevApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  /// Memastikan URL endpoint memakai skema HTTPS yang valid.
  static Uri requireHttpsUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(rawUrl, 'rawUrl', 'URL endpoint tidak valid.');
    }
    if (uri.scheme.toLowerCase() != 'https') {
      throw ArgumentError.value(
        rawUrl,
        'rawUrl',
        'Komunikasi wajib menggunakan HTTPS (skema "${uri.scheme}" ditolak).',
      );
    }
    return uri;
  }
}
