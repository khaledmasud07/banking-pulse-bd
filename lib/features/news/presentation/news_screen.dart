import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/ios_screen_header.dart';
import '../providers/news_provider.dart';
import 'news_reader_screen.dart';
import 'widgets/news_card.dart';

/// News Tab with Apple News-style editorial feed and native in-app reader.
class NewsScreen extends ConsumerWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final articles = ref.watch(newsArticlesProvider);
    final bottomSpace = MediaQuery.paddingOf(context).bottom + 104;
    final featured = articles.first;
    final rest = articles.skip(1).toList(growable: false);

    return ColoredBox(
      color: AppColors.background(brightness),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              14,
            ),
            sliver: const SliverToBoxAdapter(
              child: IosScreenHeader(
                eyebrow: 'SECTOR BRIEFING',
                title: 'News',
              ),
            ),
          ),

          // Featured editorial story
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: NewsCard(
                article: featured,
                featured: true,
                onTap: () => pushNewsReader(context, featured),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Text(
                'LATEST BRIEFINGS',
                style: AppTextStyles.categoryTag(brightness),
              ),
            ),
          ),

          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomSpace),
            sliver: SliverList.separated(
              itemCount: rest.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final article = rest[index];
                return NewsCard(
                  article: article,
                  onTap: () => pushNewsReader(context, article),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
