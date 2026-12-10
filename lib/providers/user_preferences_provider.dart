import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/models/user.dart';
import 'package:mpibrasil/providers/api_client.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';

part 'user_preferences_provider.g.dart';

@Riverpod(keepAlive: true)
class UserPreferencesNotifier extends _$UserPreferencesNotifier {
  final Set<String> _togglingFavorites = {};

  @override
  User build() {
    return User.empty();
  }

  Authenticated? get _currentSession {
    final authState = ref.read(authNotifierProvider).valueOrNull;
    return authState is Authenticated ? authState : null;
  }

  bool _isSameSession(int sessionId) =>
      _currentSession?.sessionId == sessionId;

  Future<void> fetchUserData() async {
    final session = _currentSession;
    if (session == null) return;

    final raw = await ref
        .read(apiClientProvider)
        .getJson('/users/${session.userId}.json');
    if (!_isSameSession(session.sessionId)) return;
    if (raw != null && raw is! Map<String, dynamic>) {
      throw const ApiException('INVALID_RESPONSE');
    }

    final responseData = raw == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(raw as Map<String, dynamic>);
    responseData['id'] = session.userId;

    state = User.fromJson(responseData);
  }

  Future<void> updateUserData({
    String? name,
    String? occupation,
    DateTime? birthDate,
  }) async {
    final session = _currentSession;
    if (session == null) return;

    await ref.read(apiClientProvider).patchJson(
      '/users/${session.userId}.json',
      {
        if (name != null) 'name': name,
        if (occupation != null) 'occupation': occupation,
        if (birthDate != null) 'birth_date': birthDate.toString(),
      },
    );
    if (!_isSameSession(session.sessionId)) return;

    state = state.copyWith(
      name: name ?? state.name,
      occupation: occupation ?? state.occupation,
      birthDate: birthDate ?? state.birthDate,
    );
  }

  bool isFavorite(String medId) {
    return state.favorites?.containsKey(medId) ?? false;
  }

  Future<bool> toggleFavorite(String medId) async {
    final session = _currentSession;
    if (session == null || !_togglingFavorites.add(medId)) return false;

    final newStatus = !isFavorite(medId);
    final path = '/users/${session.userId}/favorites/$medId.json';

    try {
      final api = ref.read(apiClientProvider);
      if (newStatus) {
        await api.putJson(path, true);
      } else {
        await api.delete(path);
      }
      if (!_isSameSession(session.sessionId)) return false;

      final updatedFavorites = Map<String, bool>.from(state.favorites ?? {});
      if (newStatus) {
        updatedFavorites[medId] = true;
      } else {
        updatedFavorites.remove(medId);
      }
      state = state.copyWith(favorites: updatedFavorites);
      return true;
    } finally {
      if (_isSameSession(session.sessionId)) {
        _togglingFavorites.remove(medId);
      }
    }
  }

  Future<void> sendReport(
    String medId,
    String medActiveIngredient,
    String errorType,
  ) async {
    final session = _currentSession;
    if (session == null) return;

    await ref.read(apiClientProvider).postJson(
      '/app_reports.json',
      {
        'user': session.userId,
        'med_id': medId,
        'med_active_ingredient': medActiveIngredient,
        'error_type': errorType,
        'date': DateTime.now().toString(),
      },
    );
  }

  void reset() {
    _togglingFavorites.clear();
    state = User.empty();
  }
}
