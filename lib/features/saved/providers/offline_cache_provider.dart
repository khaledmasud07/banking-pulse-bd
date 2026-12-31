import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/offline_cache_service.dart';
import '../../circulars/models/circular_model.dart';
import '../models/offline_circular_model.dart';

final offlineCacheServiceProvider = Provider<OfflineCacheService>((ref) {
  return OfflineCacheService();
});

@immutable
class OfflineCacheState {
  const OfflineCacheState({
    this.items = const {},
    this.verifiedPageCounts = const {},
    this.downloadingIds = const {},
    this.lastErrorById = const {},
    this.isLoaded = false,
  });

  final Map<String, OfflineCircularModel> items;
  final Map<String, int> verifiedPageCounts;
  final Set<String> downloadingIds;
  final Map<String, String> lastErrorById;
  final bool isLoaded;

  bool isCached(String circularId) => items.containsKey(circularId);
  bool isDownloading(String circularId) => downloadingIds.contains(circularId);
  OfflineCircularModel? entryFor(String circularId) => items[circularId];
  String? errorFor(String circularId) => lastErrorById[circularId];

  int? verifiedPageCountFor(String circularId) =>
      items[circularId]?.actualPageCount ?? verifiedPageCounts[circularId];

  int get totalBytes =>
      items.values.fold<int>(0, (sum, e) => sum + e.fileSizeBytes);

  String get formattedTotalStorage => formatBytes(totalBytes);

  OfflineCacheState copyWith({
    Map<String, OfflineCircularModel>? items,
    Map<String, int>? verifiedPageCounts,
    Set<String>? downloadingIds,
    Map<String, String>? lastErrorById,
    bool? isLoaded,
  }) {
    return OfflineCacheState(
      items: items ?? this.items,
      verifiedPageCounts: verifiedPageCounts ?? this.verifiedPageCounts,
      downloadingIds: downloadingIds ?? this.downloadingIds,
      lastErrorById: lastErrorById ?? this.lastErrorById,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class OfflineCacheNotifier extends Notifier<OfflineCacheState> {
  @override
  OfflineCacheState build() {
    Future.microtask(load);
    return const OfflineCacheState();
  }

  Future<void> load() async {
    if (state.isLoaded) return;
    final service = ref.read(offlineCacheServiceProvider);
    final items = await service.readAllCached();
    final pageCounts = await service.readVerifiedPageCounts();
    state = state.copyWith(
      items: items,
      verifiedPageCounts: pageCounts,
      isLoaded: true,
    );
  }

  Future<OfflineCircularModel?> cacheCircular(
    CircularModel circular, {
    String? remoteUrl,
    void Function(double progress)? onProgress,
  }) async {
    if (state.isDownloading(circular.id)) return null;
    final nextErrors = Map<String, String>.from(state.lastErrorById)
      ..remove(circular.id);
    state = state.copyWith(
      downloadingIds: {...state.downloadingIds, circular.id},
      lastErrorById: nextErrors,
    );

    final service = ref.read(offlineCacheServiceProvider);
    final entry = await service.cacheCircular(
      circular,
      remoteUrl: remoteUrl,
      onProgress: onProgress,
    );

    final nextDownloading = Set<String>.from(state.downloadingIds)
      ..remove(circular.id);
    final nextItems = Map<String, OfflineCircularModel>.from(state.items);
    if (entry != null) {
      nextItems[circular.id] = entry;
    } else if (service.lastErrorMessage != null) {
      nextErrors[circular.id] = service.lastErrorMessage!;
    }

    state = state.copyWith(
      items: nextItems,
      downloadingIds: nextDownloading,
      lastErrorById: nextErrors,
      isLoaded: true,
    );
    return entry;
  }

  Future<void> recordVerifiedPageCount(String circularId, int pageCount) async {
    if (pageCount <= 0) return;
    if (state.verifiedPageCountFor(circularId) == pageCount) return;

    final nextCounts = Map<String, int>.from(state.verifiedPageCounts)
      ..[circularId] = pageCount;
    final nextItems = Map<String, OfflineCircularModel>.from(state.items);
    final existing = nextItems[circularId];
    if (existing != null) {
      nextItems[circularId] = existing.copyWith(actualPageCount: pageCount);
    }

    state = state.copyWith(
      verifiedPageCounts: nextCounts,
      items: nextItems,
    );
    await ref
        .read(offlineCacheServiceProvider)
        .saveVerifiedPageCount(circularId, pageCount);
  }

  Future<void> removeCached(String circularId) async {
    final service = ref.read(offlineCacheServiceProvider);
    await service.removeCached(circularId);
    final nextItems = Map<String, OfflineCircularModel>.from(state.items)
      ..remove(circularId);
    state = state.copyWith(items: nextItems);
  }

  Future<void> clearAll() async {
    final service = ref.read(offlineCacheServiceProvider);
    await service.clearAllCache();
    state = state.copyWith(
      items: const {},
      verifiedPageCounts: const {},
      lastErrorById: const {},
    );
  }
}

final offlineCacheProvider =
    NotifierProvider<OfflineCacheNotifier, OfflineCacheState>(
  OfflineCacheNotifier.new,
);
