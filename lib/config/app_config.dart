class AppConfig {
  const AppConfig._();

  static String get apiBaseUrl => _stripTrailingSlash(
        _require(const String.fromEnvironment('API_BASE_URL'), 'API_BASE_URL'),
      );

  static String get firebaseApiKey => _require(
        const String.fromEnvironment('FIREBASE_API_KEY'),
        'FIREBASE_API_KEY',
      );

  static String get firebaseAuthBaseUrl {
    const value = String.fromEnvironment('FIREBASE_AUTH_BASE_URL');
    return _stripTrailingSlash(
      value.isEmpty ? 'https://identitytoolkit.googleapis.com/v1' : value,
    );
  }

  static String get firebaseTokenBaseUrl {
    const value = String.fromEnvironment('FIREBASE_TOKEN_BASE_URL');
    return _stripTrailingSlash(
      value.isEmpty ? 'https://securetoken.googleapis.com/v1' : value,
    );
  }

  /// Optional environment label (e.g. `dev`, `staging`, `pr-42`).
  /// Empty (or `prod` / `production`) in production so no indicator is shown.
  static String get appEnv => const String.fromEnvironment('APP_ENV').trim();

  static bool get isNonProductionEnv => isNonProductionEnvValue(appEnv);

  static bool isNonProductionEnvValue(String env) {
    final normalized = env.trim().toLowerCase();
    return normalized.isNotEmpty &&
        normalized != 'prod' &&
        normalized != 'production';
  }

  static String _require(String value, String name) {
    if (value.isEmpty) {
      throw StateError(
        '$name is not configured. '
        'Pass --dart-define=$name=... or --dart-define-from-file=.env.',
      );
    }
    return value;
  }

  static String _stripTrailingSlash(String url) =>
      url.replaceFirst(RegExp(r'/+$'), '');
}
