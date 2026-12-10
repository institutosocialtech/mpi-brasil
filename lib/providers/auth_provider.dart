import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:mpibrasil/config/app_config.dart';
import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/models/http_exception.dart';
import 'package:mpibrasil/providers/auth_state.dart';
import 'package:mpibrasil/providers/http_client_provider.dart';
import 'package:mpibrasil/providers/keywords_provider.dart';
import 'package:mpibrasil/providers/meds_provider.dart';
import 'package:mpibrasil/providers/user_preferences_provider.dart';

part 'auth_provider.g.dart';

@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  static const _requestTimeout = Duration(seconds: 15);
  static const _terminalRefreshErrors = {
    'TOKEN_EXPIRED',
    'USER_DISABLED',
    'USER_NOT_FOUND',
    'INVALID_REFRESH_TOKEN',
    'INVALID_GRANT_TYPE',
    'MISSING_REFRESH_TOKEN',
  };

  final _secureStorage = const FlutterSecureStorage();
  String get _authBaseUrl => AppConfig.firebaseAuthBaseUrl;
  String get _apiKey => AppConfig.firebaseApiKey;

  int _sessionGeneration = 0;
  Future<String>? _refreshInFlight;
  Future<void> _storageQueue = Future.value();

  @override
  Future<AuthState> build() async {
    return _tryAutoLogin();
  }

  Future<T> _serializeStorage<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _storageQueue = _storageQueue.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<AuthState> _tryAutoLogin() async {
    final data = await _serializeStorage(
      () => _secureStorage.read(key: 'userData'),
    );
    if (data == null) return const Unauthenticated();

    final localData = json.decode(data) as Map<String, dynamic>;
    final token = localData['token'] as String?;
    final refreshToken = localData['refreshToken'] as String?;
    final userId = localData['userId'] as String?;
    final expirationDateString = localData['expirationDate'] as String?;

    if (token == null ||
        refreshToken == null ||
        userId == null ||
        expirationDateString == null) {
      return const Unauthenticated();
    }

    // Even if the stored token is expired, return it so the first API call
    // goes through the single 401 refresh-and-retry path (and keeps the session
    // intact when starting offline).
    return Authenticated(
      token: token,
      userId: userId,
      refreshToken: refreshToken,
      expirationDate: DateTime.parse(expirationDateString),
      sessionId: ++_sessionGeneration,
    );
  }

  Future<String> refreshToken({
    required String staleToken,
    required int sessionId,
  }) async {
    final current = state.valueOrNull;
    if (!_isCurrentSession(sessionId) || current is! Authenticated) {
      throw const UnauthorizedException();
    }
    if (current.token != staleToken) {
      return current.token;
    }

    final existing = _refreshInFlight;
    if (existing != null) {
      return existing;
    }

    final future = _performRefresh(current);
    _refreshInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    }
  }

  Future<String> _performRefresh(Authenticated session) async {
    try {
      final auth = await _requestTokenRefresh(
        session.refreshToken,
        session.sessionId,
      );
      if (!_isCurrentSession(session.sessionId)) {
        throw const UnauthorizedException();
      }
      state = AsyncData(auth);
      await _storeLocalDataIfCurrent(auth, session.sessionId)
          .catchError((_) => false);
      if (!_isCurrentSession(session.sessionId)) {
        throw const UnauthorizedException();
      }
      return auth.token;
    } on UnauthorizedException {
      if (_isCurrentSession(session.sessionId)) {
        await logout();
      }
      rethrow;
    }
  }

  bool _isCurrentSession(int sessionId) {
    final current = state.valueOrNull;
    return _sessionGeneration == sessionId &&
        current is Authenticated &&
        current.sessionId == sessionId;
  }

  Future<Authenticated> _requestTokenRefresh(
    String refreshToken,
    int sessionId,
  ) async {
    final url = '${AppConfig.firebaseTokenBaseUrl}/token?key=$_apiKey';

    try {
      final requestBody = json.encode({
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
      });

      final response = await ref
          .read(httpClientProvider)
          .post(Uri.parse(url), body: requestBody)
          .timeout(_requestTimeout);

      if (response.statusCode == 429 || response.statusCode >= 500) {
        throw ApiException(
          'HTTP_${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      final responseData = json.decode(response.body) as Map<String, dynamic>;
      final rawError = responseData['error'];
      if (response.statusCode >= 400 || rawError != null) {
        final errorMessage = rawError is Map<String, dynamic>
            ? rawError['message'] as String?
            : rawError as String?;
        if (errorMessage != null &&
            _terminalRefreshErrors.contains(errorMessage)) {
          throw UnauthorizedException(errorMessage);
        }
        throw ApiException(
          errorMessage ?? 'HTTP_${response.statusCode}',
          statusCode: response.statusCode,
        );
      }

      final expiresIn = int.parse(responseData['expires_in'] as String);
      return Authenticated(
        token: responseData['id_token'] as String,
        userId: responseData['user_id'] as String,
        refreshToken: responseData['refresh_token'] as String,
        expirationDate: DateTime.now().add(Duration(seconds: expiresIn)),
        sessionId: sessionId,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('REQUEST_TIMEOUT');
    } on http.ClientException catch (error) {
      throw ApiException(error.message);
    } on FormatException {
      throw const ApiException('INVALID_RESPONSE');
    } on Exception catch (error) {
      throw ApiException(error.toString());
    }
  }

  Future<bool> _storeLocalDataIfCurrent(
    Authenticated auth,
    int expectedGeneration,
  ) {
    final data = json.encode({
      'token': auth.token,
      'refreshToken': auth.refreshToken,
      'userId': auth.userId,
      'expirationDate': auth.expirationDate.toIso8601String(),
    });

    return _serializeStorage(() async {
      if (_sessionGeneration != expectedGeneration) return false;
      await _secureStorage.write(key: 'userData', value: data);
      return _sessionGeneration == expectedGeneration;
    });
  }

  Future<void> _deleteLocalData() {
    return _serializeStorage(() => _secureStorage.delete(key: 'userData'));
  }

  Future<void> _authenticate(String email, String password, String urlSegment) async {
    final url = '$_authBaseUrl/accounts:$urlSegment?key=$_apiKey';

    final requestBody = json.encode({
      'email': email,
      'password': password,
      'returnSecureToken': true,
    });

    final response = await ref
        .read(httpClientProvider)
        .post(Uri.parse(url), body: requestBody)
        .timeout(_requestTimeout);
    final responseData = json.decode(response.body);

    if (responseData['error'] != null) {
      throw HttpException(responseData['error']['message']);
    }

    final token = responseData['idToken'] as String;
    final refreshToken = responseData['refreshToken'] as String;
    final userId = responseData['localId'] as String;
    final expiresIn = int.parse(responseData['expiresIn'] as String);
    final expirationDate = DateTime.now().add(Duration(seconds: expiresIn));

    final sessionId = ++_sessionGeneration;
    _refreshInFlight = null;

    final auth = Authenticated(
      token: token,
      userId: userId,
      refreshToken: refreshToken,
      expirationDate: expirationDate,
      sessionId: sessionId,
    );

    final stored = await _storeLocalDataIfCurrent(auth, sessionId);
    if (!stored) return;

    state = AsyncData(auth);
  }

  Future<void> login(String email, String password) async {
    await _authenticate(email, password, 'signInWithPassword');
  }

  Future<void> signup(String email, String password) async {
    await _authenticate(email, password, 'signUp');
  }

  Future<void> logout() async {
    ++_sessionGeneration;
    _refreshInFlight = null;
    ref.read(keywordsNotifierProvider.notifier).reset();
    ref.read(medsNotifierProvider.notifier).reset();
    ref.read(userPreferencesNotifierProvider.notifier).reset();
    state = const AsyncData(Unauthenticated());
    await _deleteLocalData();
  }

  Future<void> forgotPassword(String email) async {
    final url = '$_authBaseUrl/accounts:sendOobCode?key=$_apiKey';

    final requestBody = json.encode({
      'requestType': 'PASSWORD_RESET',
      'email': email,
    });

    final response = await ref
        .read(httpClientProvider)
        .post(Uri.parse(url), body: requestBody)
        .timeout(_requestTimeout);
    final responseData = json.decode(response.body);

    if (responseData['error'] != null) {
      throw HttpException(responseData['error']['message']);
    }
  }

  Future<void> deleteAccount() async {
    final currentState = state.valueOrNull;
    if (currentState is! Authenticated) {
      throw HttpException('MISSING_ID_TOKEN');
    }

    var idToken = currentState.token;
    if (currentState.expirationDate.isBefore(DateTime.now())) {
      idToken = await refreshToken(
        staleToken: currentState.token,
        sessionId: currentState.sessionId,
      );
    }

    final url = '$_authBaseUrl/accounts:delete?key=$_apiKey';

    final response = await ref
        .read(httpClientProvider)
        .post(
          Uri.parse(url),
          body: json.encode({'idToken': idToken}),
        )
        .timeout(_requestTimeout);

    final responseData = json.decode(response.body);

    if (responseData['error'] != null) {
      throw HttpException(responseData['error']['message']);
    }
  }
}
