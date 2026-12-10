import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:mpibrasil/config/app_config.dart';
import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';
import 'package:mpibrasil/providers/http_client_provider.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    ref: ref,
    client: ref.watch(httpClientProvider),
  );
});

class ApiClient {
  static const _timeout = Duration(seconds: 15);

  final Ref _ref;
  final http.Client _client;

  ApiClient({
    required Ref ref,
    required http.Client client,
  })  : _ref = ref,
        _client = client;

  Future<Object?> getJson(String path) async {
    final response = await _send('GET', path);
    return _decodeJsonBody(response.body);
  }

  Future<void> patchJson(String path, Object body) async {
    await _send('PATCH', path, body: body);
  }

  Future<void> putJson(String path, Object body) async {
    await _send('PUT', path, body: body);
  }

  Future<void> postJson(String path, Object body) async {
    await _send('POST', path, body: body);
  }

  Future<void> delete(String path) async {
    await _send('DELETE', path);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
  }) async {
    final authState = _ref.read(authNotifierProvider).valueOrNull;
    if (authState is! Authenticated) {
      throw const UnauthorizedException();
    }

    final initialToken = authState.token;
    final authEpoch = authState.authEpoch;
    var response = await _execute(method, path, initialToken, body: body);

    if (response.statusCode == 401) {
      final refreshedToken = await _ref
          .read(authNotifierProvider.notifier)
          .refreshToken(staleToken: initialToken, authEpoch: authEpoch);
      final currentAuth = _ref.read(authNotifierProvider).valueOrNull;
      if (currentAuth is! Authenticated || currentAuth.authEpoch != authEpoch) {
        throw const UnauthorizedException();
      }
      response = await _execute(method, path, refreshedToken, body: body);
    }

    if (response.statusCode == 401) {
      throw const UnauthorizedException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'HTTP_${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    return response;
  }

  Future<http.Response> _execute(
    String method,
    String path,
    String token, {
    Object? body,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$normalizedPath')
        .replace(queryParameters: {'auth': token});
    final encodedBody = body == null ? null : json.encode(body);

    try {
      final Future<http.Response> requestFuture;
      switch (method) {
        case 'GET':
          requestFuture = _client.get(uri);
          break;
        case 'PATCH':
          requestFuture = _client.patch(uri, body: encodedBody);
          break;
        case 'PUT':
          requestFuture = _client.put(uri, body: encodedBody);
          break;
        case 'POST':
          requestFuture = _client.post(uri, body: encodedBody);
          break;
        case 'DELETE':
          requestFuture = _client.delete(uri);
          break;
        default:
          throw ArgumentError.value(method, 'method', 'Unsupported HTTP method');
      }
      return await requestFuture.timeout(_timeout);
    } on TimeoutException {
      throw const ApiException('REQUEST_TIMEOUT');
    } on http.ClientException catch (error) {
      throw ApiException(error.message);
    } on Exception catch (error) {
      throw ApiException(error.toString());
    }
  }

  Object? _decodeJsonBody(String rawBody) {
    final body = rawBody.trim();
    if (body == 'null') {
      return null;
    }
    if (body.isEmpty) {
      throw const ApiException('INVALID_RESPONSE');
    }
    try {
      return json.decode(body);
    } on FormatException {
      throw const ApiException('INVALID_RESPONSE');
    }
  }
}
