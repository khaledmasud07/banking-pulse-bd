import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/repositories_provider.dart';
import '../data/mock_news_data.dart';
import '../models/news_article_model.dart';

/// Holds live Supabase news articles when configured, starting immediately with
/// `MockNewsData.articles` for instant offline-first rendering.
class NewsArticlesNotifier extends Notifier<List<NewsArticleModel>> {
  @override
  List<NewsArticleModel> build() {
    Future.microtask(refresh);
    return MockNewsData.articles;
  }

  Future<void> refresh() async {
    final repo = ref.read(newsRepositoryProvider);
    final articles = await repo.fetchArticles();
    state = articles;
  }
}

final newsArticlesProvider =
    NotifierProvider<NewsArticlesNotifier, List<NewsArticleModel>>(
  NewsArticlesNotifier.new,
);
