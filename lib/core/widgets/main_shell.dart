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
import 'glass_tab_bar.dart';

/// Root navigation shell hosting all 5 tabs over a floating frosted glass bar
/// and monitoring app resume for newly published Bangladesh Bank circulars.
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

  @override
  void initState() {
    super.initState();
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

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(navigationIndexProvider);

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutExpo,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.025, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey(selectedIndex),
              child: _pages[selectedIndex],
            ),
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
