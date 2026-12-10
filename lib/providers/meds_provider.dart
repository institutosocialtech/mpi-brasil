import 'package:diacritic/diacritic.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:mpibrasil/models/api_exception.dart';
import 'package:mpibrasil/models/med.dart';
import 'package:mpibrasil/providers/api_client.dart';
import 'package:mpibrasil/providers/auth_provider.dart';
import 'package:mpibrasil/providers/auth_state.dart';

part 'meds_provider.g.dart';

@Riverpod(keepAlive: true)
class MedsNotifier extends _$MedsNotifier {
  @override
  Future<List<Med>> build() async {
    return [];
  }

  Future<void> fetchMedsFromDB({bool force = false}) async {
    final currentMeds = state.valueOrNull ?? [];
    if (!force && currentMeds.isNotEmpty) {
      return;
    }

    final session = ref.read(authNotifierProvider).valueOrNull;
    if (session is! Authenticated) return;

    final raw = await ref.read(apiClientProvider).getJson('/v2_0_0/pt/meds.json');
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

    final loadedMeds = <Med>[];
    raw.forEach((firebaseId, value) {
      final entry = Map<String, dynamic>.from(value as Map<String, dynamic>);
      entry['id'] = firebaseId;
      loadedMeds.add(Med.fromJson(entry));
    });

    loadedMeds.sort((a, b) => removeDiacritics(a.name)
        .toUpperCase()
        .compareTo(removeDiacritics(b.name).toUpperCase()));

    state = AsyncData(loadedMeds);
  }

  Med? findById(String medId) {
    final meds = state.valueOrNull;
    if (meds == null) return null;
    try {
      return meds.firstWhere((element) => element.id == medId);
    } catch (_) {
      return null;
    }
  }

  List<Med> get meds => state.valueOrNull ?? [];

  void reset() {
    state = const AsyncData([]);
  }
}
