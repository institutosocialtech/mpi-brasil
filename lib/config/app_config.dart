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
