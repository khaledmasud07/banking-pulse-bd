import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/gemini_summary_service.dart';
import '../../circulars/models/circular_model.dart';
import '../models/ai_summary_model.dart';

final geminiSummaryServiceProvider = Provider<GeminiSummaryService>((ref) {
  return GeminiSummaryService();
});

class AiSummaryRequest {
  const AiSummaryRequest({
    required this.circular,
    required this.language,
  });

  final CircularModel circular;
  final AiSummaryLanguage language;

  @override
  bool operator ==(Object other) =>
      other is AiSummaryRequest &&
      other.circular.id == circular.id &&
      other.language == language;

  @override
  int get hashCode => Object.hash(circular.id, language);
}

final aiSummaryCacheProvider =
    NotifierProvider<AiSummaryCacheNotifier, Map<String, AsyncValue<AiSummaryModel>>>(
  AiSummaryCacheNotifier.new,
);

class AiSummaryCacheNotifier
    extends Notifier<Map<String, AsyncValue<AiSummaryModel>>> {
  @override
  Map<String, AsyncValue<AiSummaryModel>> build() => const {};

  String _key(String circularId, AiSummaryLanguage language) =>
      '${circularId}_${language.code}';

  AsyncValue<AiSummaryModel>? entry(
    String circularId,
    AiSummaryLanguage language,
  ) {
    return state[_key(circularId, language)];
  }

  Future<void> load({
    required CircularModel circular,
    required AiSummaryLanguage language,
    bool forceRefresh = false,
  }) async {
    final key = _key(circular.id, language);
    final existing = state[key];
    if (!forceRefresh && existing is AsyncData<AiSummaryModel>) {
      return;
    }

    state = {...state, key: const AsyncLoading<AiSummaryModel>()};

    final service = ref.read(geminiSummaryServiceProvider);
    final summary = await service.getSummary(
      circular: circular,
      language: language,
      forceRefresh: forceRefresh,
    );

    state = {...state, key: AsyncData(summary)};
  }
}
