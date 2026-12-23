import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Top-level tab destinations in the frosted glass bottom tab bar.
enum AppTab {
  dashboard(label: 'Dashboard'),
  circulars(label: 'Circulars'),
  search(label: 'Search'),
  news(label: 'News'),
  saved(label: 'Saved');

  const AppTab({required this.label});

  final String label;
}

class NavigationIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index < 0 || index >= AppTab.values.length) return;
    state = index;
  }

  void selectTab(AppTab tab) {
    state = tab.index;
  }
}

final navigationIndexProvider =
    NotifierProvider<NavigationIndexNotifier, int>(
  NavigationIndexNotifier.new,
);
