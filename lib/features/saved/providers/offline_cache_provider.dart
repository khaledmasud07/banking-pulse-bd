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
    this.downloadingIds = const {},
    this.isLoaded = false,
  });

  final Map<String, OfflineCircularModel> items;
  final Set<String> downloadingIds;
  final bool isLoaded;

  bool isCached(String circularId) => items.containsKey(circularId);
  bool isDownloading(String circularId) => downloadingIds.contains(circularId);
  OfflineCircularModel? entryFor(String circularId) => items[circularId];

  int get totalBytes =>
      items.values.fold<int>(0, (sum, e) => sum + e.fileSizeBytes);

  String get formattedTotalStorage => formatBytes(totalBytes);

  OfflineCacheState copyWith({
    Map<String, OfflineCircularModel>? items,
    Set<String>? downloadingIds,
    bool? isLoaded,
  }) {
    return OfflineCacheState(
      items: items ?? this.items,
      downloadingIds: downloadingIds ?? this.downloadingIds,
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
    state = state.copyWith(items: items, isLoaded: true);
  }

  Future<OfflineCircularModel?> cacheCircular(CircularModel circular) async {
    if (state.isDownloading(circular.id)) return null;
    state = state.copyWith(
      downloadingIds: {...state.downloadingIds, circular.id},
    );

    final service = ref.read(offlineCacheServiceProvider);
    final entry = await service.cacheCircular(circular);

    final nextDownloading = Set<String>.from(state.downloadingIds)
      ..remove(circular.id);
    final nextItems = Map<String, OfflineCircularModel>.from(state.items);
    if (entry != null) {
      nextItems[circular.id] = entry;
    }

    state = state.copyWith(
      items: nextItems,
      downloadingIds: nextDownloading,
      isLoaded: true,
    );
    return entry;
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
    state = state.copyWith(items: const {});
  }
}

final offlineCacheProvider =
    NotifierProvider<OfflineCacheNotifier, OfflineCacheState>(
  OfflineCacheNotifier.new,
);
