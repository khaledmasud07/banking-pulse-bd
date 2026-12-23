import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/circulars/data/mock_circulars_data.dart';
import '../../features/saved/providers/offline_cache_provider.dart';
import 'repositories_provider.dart';

/// Global bookmark state shared across Circulars, Search, News, and Saved tabs.
@immutable
class BookmarksState {
  const BookmarksState({
    this.circularIds = const {'brpd_14_2026', 'feid_22_2026'},
    this.articleIds = const {'news_npl_rules_2026'},
  });

  final Set<String> circularIds;
  final Set<String> articleIds;

  bool isCircularSaved(String id) => circularIds.contains(id);
  bool isArticleSaved(String id) => articleIds.contains(id);

  int get totalCount => circularIds.length + articleIds.length;

  BookmarksState copyWith({
    Set<String>? circularIds,
    Set<String>? articleIds,
  }) {
    return BookmarksState(
      circularIds: circularIds ?? this.circularIds,
      articleIds: articleIds ?? this.articleIds,
    );
  }
}

class BookmarksNotifier extends Notifier<BookmarksState> {
  static const String _circularsKey = 'bookmarks_circulars_v1';
  static const String _articlesKey = 'bookmarks_articles_v1';

  @override
  BookmarksState build() {
    Future.microtask(_load);
    return const BookmarksState();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawCirc = prefs.getString(_circularsKey);
    final rawArt = prefs.getString(_articlesKey);
    if (rawCirc == null && rawArt == null) return;

    Set<String> decode(String? raw, Set<String> fallback) {
      if (raw == null || raw.isEmpty) return fallback;
      try {
        return (jsonDecode(raw) as List<dynamic>)
            .map((e) => e.toString())
            .toSet();
      } catch (_) {
        return fallback;
      }
    }

    state = BookmarksState(
      circularIds: decode(rawCirc, state.circularIds),
      articleIds: decode(rawArt, state.articleIds),
    );
  }

  Future<void> _persist(BookmarksState next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _circularsKey,
      jsonEncode(next.circularIds.toList()),
    );
    await prefs.setString(
      _articlesKey,
      jsonEncode(next.articleIds.toList()),
    );
  }

  /// Toggles circular bookmark, auto-caches its PDF offline when bookmarked,
  /// and returns the new saved state.
  bool toggleCircular(String id) {
    final next = Set<String>.from(state.circularIds);
    final added = next.add(id);
    if (!added) next.remove(id);
    final updated = state.copyWith(circularIds: next);
    state = updated;
    _persist(updated);

    if (added) {
      final circular = MockCircularsData.findById(id);
      if (circular != null) {
        Future.microtask(
          () => ref.read(offlineCacheProvider.notifier).cacheCircular(circular),
        );
      }
    }
    Future.microtask(
      () => ref.read(userSyncRepositoryProvider).syncBookmark(
            itemType: 'circular',
            itemId: id,
            saved: added,
          ),
    );
    return added;
  }

  /// Toggles article bookmark and returns the new saved state.
  bool toggleArticle(String id) {
    final next = Set<String>.from(state.articleIds);
    final added = next.add(id);
    if (!added) next.remove(id);
    final updated = state.copyWith(articleIds: next);
    state = updated;
    _persist(updated);
    Future.microtask(
      () => ref.read(userSyncRepositoryProvider).syncBookmark(
            itemType: 'news',
            itemId: id,
            saved: added,
          ),
    );
    return added;
  }
}

final bookmarksProvider =
    NotifierProvider<BookmarksNotifier, BookmarksState>(
  BookmarksNotifier.new,
);
