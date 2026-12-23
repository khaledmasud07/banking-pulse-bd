import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/circulars/presentation/circulars_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/news/presentation/news_screen.dart';
import '../../features/saved/presentation/saved_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../providers/navigation_provider.dart';
import 'glass_tab_bar.dart';

/// Root navigation shell hosting all 5 tabs over a floating frosted glass bar.
class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const List<Widget> _pages = [
    DashboardScreen(),
    CircularsScreen(),
    SearchScreen(),
    NewsScreen(),
    SavedScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(navigationIndexProvider);

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: selectedIndex,
            children: _pages,
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: GlassTabBar(
              selectedIndex: selectedIndex,
              onSelect: (index) =>
                  ref.read(navigationIndexProvider.notifier).select(index),
            ),
          ),
        ],
      ),
    );
  }
}
