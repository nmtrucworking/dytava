import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'database/comparison_database.dart';

/// OS reminders survive process death. Expired payloads are removed on the next
/// foreground refresh; mobile operating systems do not guarantee background work.
final class RecentRetentionNotifications {
  RecentRetentionNotifications._() : _testing = false;
  @visibleForTesting
  RecentRetentionNotifications.forTesting() : _testing = true;
  final bool _testing;
  static final instance = RecentRetentionNotifications._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;
  Future<void>? _permissionRequest;
  Future<void> _queue = Future.value();
  VoidCallback? onOpenRecent;
  VoidCallback? onOpenExport;
  int _exportNotificationSeq = 0;

  bool get _supported =>
      _testing ||
      !kIsWeb &&
          !Platform.environment.containsKey('FLUTTER_TEST') &&
          (Platform.isAndroid || Platform.isIOS);

  Future<void> _initialize() async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_recent'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload ?? '';
        if (payload.startsWith('export:')) {
          onOpenExport?.call();
        } else {
          onOpenRecent?.call();
        }
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      final payload = launch?.notificationResponse?.payload ?? '';
      if (payload.startsWith('export:')) {
        onOpenExport?.call();
      } else {
        onOpenRecent?.call();
      }
    }
  }

  Future<void> _ensureNotificationPermissions() {
    final inflight = _permissionRequest;
    if (inflight != null) return inflight;
    final request = () async {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true, badge: false);
    }();
    _permissionRequest = request;
    return request.whenComplete(() {
      if (identical(_permissionRequest, request)) {
        _permissionRequest = null;
      }
    });
  }

  /// Posts an immediate local notification when a report export finishes.
  Future<void> notifyExportCompleted({
    required String fileName,
    required String formatLabel,
    required bool isVietnamese,
  }) async {
    if (!_supported) return;
    try {
      await (_initializing ??= _initialize());
      await _ensureNotificationPermissions();
      final id = 2000000 + (++_exportNotificationSeq % 100000);
      final title = isVietnamese
          ? 'Xuất báo cáo thành công'
          : 'Report export complete';
      final body = isVietnamese
          ? '$formatLabel ($fileName) đã sẵn sàng. Nhấn để mở và lưu về máy.'
          : '$formatLabel ($fileName) is ready. Tap to open and save.';
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'export_completed',
            'Report exports',
            channelDescription: 'Notifications when report exports complete',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        payload: 'export:$fileName',
      );
    } catch (error) {
      debugPrint('Export completion notification unavailable: $error');
    }
  }

  /// Serializing reconciliation prevents a stale refresh from restoring a
  /// reminder after the user deletes or extends a record.
  Future<void> sync({required bool isVietnamese}) {
    if (!_supported) return Future.value();
    _queue = _queue.then((_) => _sync(isVietnamese)).catchError((Object error) {
      debugPrint('Recent reminder unavailable: $error');
    });
    return _queue;
  }

  Future<void> _sync(bool isVi) async {
    await (_initializing ??= _initialize());
    final database = ComparisonDatabase.instance;
    final sessions = await database.listRecentSessions(limit: 100000);
    final db = await database.database;
    if (sessions.isNotEmpty) {
      final asked = await db.query(
        'app_preferences',
        where: 'pref_key = ?',
        whereArgs: ['recent_notification_permission_requested'],
      );
      if (asked.isEmpty) {
        await _ensureNotificationPermissions();
        await db.insert('app_preferences', {
          'pref_key': 'recent_notification_permission_requested',
          'pref_value': 'true',
        });
      }
    }
    final now = DateTime.now();
    // iOS allows 64 pending notifications. Grouping by warning instant keeps
    // batches of comparisons from exhausting this system limit.
    final groups = <int, List<SavedSessionSummary>>{};
    for (final session in sessions) {
      final warning = session.expiresAt.subtract(const Duration(hours: 6));
      if (warning.isAfter(now)) {
        final minute = warning.millisecondsSinceEpoch ~/ 60000;
        groups.putIfAbsent(minute, () => []).add(session);
      }
    }
    final pending = await _plugin.pendingNotificationRequests();
    final desired =
        <int, ({String title, String body, String payload, DateTime at})>{};
    final minutes = groups.keys.toList()..sort();
    for (final minute in minutes.take(60)) {
      final items = groups[minute]!;
      // Positive stable IDs in a dedicated range; independent of Dart hashCode.
      final id = 1000000000 + minute % 1000000000;
      final title = isVi ? 'Đối chiếu sắp được xoá' : 'Comparisons expire soon';
      final body = items.length == 1
          ? (isVi
                ? '${items.first.labelA} · còn 6 giờ. Mở Recent để xem.'
                : '${items.first.labelA} · 6 hours left. Open Recent to review.')
          : (isVi
                ? '${items.length} đối chiếu sẽ xoá sau 6 giờ. Mở Recent để xem.'
                : '${items.length} comparisons expire in 6 hours. Open Recent to review.');
      final payload =
          'recent:$minute:${items.map((s) => s.sessionId).join(',')}:$isVi';
      // Round up so the reminder never appears before the six-hour window.
      final at = items
          .map((s) => s.expiresAt.subtract(const Duration(hours: 6)))
          .reduce((a, b) => a.isAfter(b) ? a : b);
      desired[id] = (title: title, body: body, payload: payload, at: at);
    }
    for (final request in pending) {
      if (request.payload?.startsWith('recent:') == true &&
          !desired.containsKey(request.id)) {
        await _plugin.cancel(request.id);
      }
    }
    for (final entry in desired.entries) {
      final reminder = entry.value;
      if (pending.any(
        (p) => p.id == entry.key && p.payload == reminder.payload,
      )) {
        continue;
      }
      await _plugin.zonedSchedule(
        entry.key,
        reminder.title,
        reminder.body,
        tz.TZDateTime.from(reminder.at, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'recent_retention',
            'Recent comparisons',
            channelDescription: 'Reminders before saved comparisons expire',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: reminder.payload,
      );
    }
  }
}
