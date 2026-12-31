import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/circulars/presentation/circulars_screen.dart';
import '../../features/circulars/providers/circulars_provider.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/news/presentation/news_screen.dart';
import '../../features/saved/presentation/saved_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../providers/navigation_provider.dart';
import '../providers/notification_preferences_provider.dart';
import '../services/circular_notification_service.dart';
import '../utils/haptics.dart';
import 'glass_tab_bar.dart';

/// Root navigation shell hosting all 5 tabs inside a swipeable `PageView`
/// (`BouncingScrollPhysics`) synced bi-directionally with the floating glass tab bar.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  static const List<Widget> _pages = [
    DashboardScreen(),
    CircularsScreen(),
    SearchScreen(),
    NewsScreen(),
    SavedScreen(),
  ];

  late final PageController _pageController;
  bool _isAnimatingTabTap = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: ref.read(navigationIndexProvider),
    );
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      if (!mounted) return;
      await CircularNotificationService.instance.initialize(
        readPrefs: () => ref.read(notificationPreferencesProvider),
      );
      CircularNotificationService.instance
          .updateCatalog(ref.read(circularsDataProvider));
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    CircularNotificationService.instance.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(circularsDataProvider.notifier).refresh();
    }
  }

  void _animateToTab(int index) {
    if (!_pageController.hasClients) return;
    final currentPage = _pageController.page?.round();
    if (currentPage == index) return;
    _isAnimatingTabTap = true;
    _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutExpo,
        )
        .whenComplete(() {
          if (mounted) _isAnimatingTabTap = false;
        });
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(navigationIndexProvider);
    ref.listen<int>(navigationIndexProvider, (_, next) {
      _animateToTab(next);
    });

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              if (_isAnimatingTabTap) return;
              if (index != ref.read(navigationIndexProvider)) {
                AppHaptics.selection();
                ref.read(navigationIndexProvider.notifier).select(index);
              }
            },
            children: _pages,
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: GlassTabBar(
              selectedIndex: selectedIndex,
              pageController: _pageController,
              onSelect: (index) {
                ref.read(navigationIndexProvider.notifier).select(index);
                _animateToTab(index);
              },
            ),
          ),
        ],
      ),
    );
  }
}
