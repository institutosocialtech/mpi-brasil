import 'package:diacritic/diacritic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/models/keyword.dart';
import 'package:mpibrasil/providers/api_client.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';

part 'keywords_provider.g.dart';

@Riverpod(keepAlive: true)
class KeywordsNotifier extends _$KeywordsNotifier {
  @override
  Future<List<Keyword>> build() async {
    return [];
  }

  Future<void> fetchKeywordsFromDB({bool force = false}) async {
    final currentKeywords = state.valueOrNull ?? [];
    if (!force && currentKeywords.isNotEmpty) {
      return;
    }

    final session = ref.read(authNotifierProvider).valueOrNull;
    if (session is! Authenticated) return;

    final raw =
        await ref.read(apiClientProvider).getJson('/v2_0_0/pt/keywords.json');
    final currentAuth = ref.read(authNotifierProvider).valueOrNull;
    if (currentAuth is! Authenticated ||
        currentAuth.sessionId != session.sessionId) {
      return;
    }
    if (raw == null) {
      state = const AsyncData([]);
      return;
    }
    if (raw is! Map<String, dynamic>) {
      throw const ApiException('INVALID_RESPONSE');
    }

    final loadedKeywords = <Keyword>[];
    raw.forEach((firebaseId, value) {
      final entry = Map<String, dynamic>.from(value as Map<String, dynamic>);
      entry['id'] = firebaseId;
      loadedKeywords.add(Keyword.fromJson(entry));
    });

    loadedKeywords.sort((a, b) => removeDiacritics(a.word)
        .toUpperCase()
        .compareTo(removeDiacritics(b.word).toUpperCase()));

    state = AsyncData(loadedKeywords);
  }

  List<Keyword> get keywords => state.valueOrNull ?? [];

  void reset() {
    state = const AsyncData([]);
  }
}
