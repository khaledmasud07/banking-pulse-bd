import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/circulars/data/mock_circulars_data.dart';
import '../../features/circulars/models/circular_model.dart';
import '../../features/circulars/presentation/circular_detail_screen.dart';
import '../providers/notification_preferences_provider.dart';
import 'supabase_config.dart';

/// Manages local circular alerts, Supabase Realtime insert subscriptions,
/// and tap-to-open navigation directly into `CircularDetailScreen`.
class CircularNotificationService {
  CircularNotificationService._();

  static final CircularNotificationService instance =
      CircularNotificationService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static const String _seenIdsKey = 'notif_seen_circular_ids_v1';
  static const String _channelId = 'bb_circular_alerts';
  static const String _channelName = 'Bangladesh Bank Circular Alerts';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  RealtimeChannel? _realtimeChannel;
  List<CircularModel> _latestCirculars = MockCircularsData.circulars;

  void updateCatalog(List<CircularModel> circulars) {
    _latestCirculars = circulars;
  }

  Future<void> initialize({
    required NotificationPreferences Function() readPrefs,
  }) async {
    if (_initialized) return;
    _initialized = true;

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          _handleNotificationTap(response.payload);
        },
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }
    } catch (e) {
      debugPrint('Local notification init skipped: $e');
    }

    _subscribeRealtime(readPrefs);
  }

  void _subscribeRealtime(NotificationPreferences Function() readPrefs) {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || _realtimeChannel != null) return;

    try {
      _realtimeChannel = client
          .channel('public:circulars_alerts')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'circulars',
            callback: (payload) async {
              final row = payload.newRecord;
              if (row.isEmpty) return;
              final deptCode =
                  (row['department'] as String? ?? 'BRPD').toUpperCase();
              final dept = BbDepartment.values.firstWhere(
                (d) => d.code == deptCode,
                orElse: () => BbDepartment.brpd,
              );
              final issueDate =
                  DateTime.tryParse(row['issue_date'] as String? ?? '') ??
                      DateTime.now();

              final model = CircularModel(
                id: (row['id'] as String?) ??
                    (row['circular_no'] as String? ?? 'new'),
                circularNumber: row['circular_no'] as String? ?? 'New Circular',
                department: dept,
                title: row['title'] as String? ?? 'New Bangladesh Bank Circular',
                summary:
                    'New ${dept.code} directive published by Bangladesh Bank.',
                keyHighlights: const [],
                issueDate: issueDate,
                effectiveDate: issueDate,
                status: CircularStatus.active,
                keywords: (row['tags'] as List<dynamic>? ?? const [])
                    .map((e) => e.toString())
                    .toList(growable: false),
                pageCount: 6,
                pdfUrl: row['pdf_url'] as String?,
              );

              _latestCirculars = [model, ..._latestCirculars];
              if (readPrefs().matchesCircular(model)) {
                await showCircularNotification(model);
              }
            },
          )
          .subscribe();
    } catch (e) {
      debugPrint('Supabase Realtime subscription skipped: $e');
    }
  }

  /// Checks newly fetched circulars against stored seen IDs and alerts on matches.
  Future<int> notifyForNewCirculars(
    List<CircularModel> incoming, {
    required NotificationPreferences prefs,
  }) async {
    _latestCirculars = incoming;
    if (!prefs.alertsEnabled || incoming.isEmpty) return 0;

    try {
      final storage = await SharedPreferences.getInstance();
      final seen = (storage.getStringList(_seenIdsKey) ?? const []).toSet();

      // First run: seed baseline IDs without spamming historical circulars.
      if (seen.isEmpty) {
        await storage.setStringList(
          _seenIdsKey,
          incoming.map((c) => c.id).toList(growable: false),
        );
        return 0;
      }

      var triggered = 0;
      for (final c in incoming) {
        if (!seen.contains(c.id)) {
          seen.add(c.id);
          if (prefs.matchesCircular(c)) {
            await showCircularNotification(c);
            triggered++;
          }
        }
      }

      if (triggered > 0) {
        await storage.setStringList(_seenIdsKey, seen.toList(growable: false));
      }
      return triggered;
    } catch (_) {
      return 0;
    }
  }

  Future<void> showCircularNotification(CircularModel circular) async {
    final title = '[${circular.department.code}] ${circular.circularNumber}';
    final body = circular.title;
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription:
          'Instant alerts when Bangladesh Bank publishes new circulars.',
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    try {
      await _plugin.show(
        id: circular.id.hashCode.abs() % 100000,
        title: title,
        body: body,
        notificationDetails: details,
        payload: circular.id,
      );
    } catch (e) {
      debugPrint('Notification show skipped: $e');
    }
  }

  Future<CircularModel> sendTestAlert(NotificationPreferences prefs) async {
    final pool = _latestCirculars.isNotEmpty
        ? _latestCirculars
        : MockCircularsData.circulars;
    final sample = pool.firstWhere(
      prefs.matchesCircular,
      orElse: () => pool.first,
    );
    await showCircularNotification(sample);
    return sample;
  }

  void _handleNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    CircularModel? target;
    for (final c in _latestCirculars) {
      if (c.id == payload) {
        target = c;
        break;
      }
    }
    target ??= MockCircularsData.findById(payload);
    if (target == null) return;

    nav.push(
      CupertinoPageRoute<void>(
        builder: (_) => CircularDetailScreen(circular: target!),
      ),
    );
  }

  void dispose() {
    _realtimeChannel?.unsubscribe();
    _realtimeChannel = null;
  }
}
