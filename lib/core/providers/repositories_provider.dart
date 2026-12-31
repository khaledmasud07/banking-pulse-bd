import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/circulars_repository.dart';
import '../repositories/dashboard_repository.dart';
import '../repositories/news_repository.dart';
import '../repositories/policy_repository.dart';
import '../repositories/user_sync_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository();
});

final policyRepositoryProvider = Provider<PolicyRepository>((ref) {
  return PolicyRepository();
});

final circularsRepositoryProvider = Provider<CircularsRepository>((ref) {
  return CircularsRepository();
});

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  return NewsRepository();
});

final userSyncRepositoryProvider = Provider<UserSyncRepository>((ref) {
  return UserSyncRepository();
});
