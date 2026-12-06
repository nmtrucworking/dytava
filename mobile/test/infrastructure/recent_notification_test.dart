import 'package:dytava/infrastructure/database/comparison_database.dart';
import 'package:dytava/infrastructure/recent_retention_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'recent_retention_test.dart' show insertSession;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final store = ComparisonDatabase.instance;
  final pending = <int, Map<String, dynamic>>{};
  final calls = <MethodCall>[];
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    sqfliteFfiInit();
    await store.init(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await store.clearAll(clearPreferences: true);
    pending.clear();
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final args = call.arguments;
          switch (call.method) {
            case 'initialize':
              return true;
            case 'requestNotificationsPermission':
              return false; // Denial must not affect retention or repeat the prompt.
            case 'getNotificationAppLaunchDetails':
              return {'notificationLaunchedApp': false};
            case 'pendingNotificationRequests':
              return pending.values.toList();
            case 'zonedSchedule':
              pending[args['id'] as int] = {
                'id': args['id'],
                'title': args['title'],
                'body': args['body'],
                'payload': args['payload'],
              };
              return null;
            case 'cancel':
              pending.remove(args['id']);
              return null;
          }
          return null;
        });
  });
  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await store.close();
  });

  test(
    'OS reminder schedules six hours before expiry, reconciles, extends and cancels',
    () async {
      final service = RecentRetentionNotifications.forTesting();
      final created = DateTime.now();
      await insertSession(await store.database, 'scheduled', created);
      await service.sync(isVietnamese: true);
      expect(pending, hasLength(1));
      final schedule =
          calls.singleWhere((c) => c.method == 'zonedSchedule').arguments
              as Map;
      expect(
        DateTime.parse('${schedule['scheduledDateTime']}Z')
            .difference(created.add(const Duration(days: 6, hours: 18)))
            .inSeconds
            .abs(),
        lessThan(2),
      );
      final oldId = pending.keys.single;
      await service.sync(isVietnamese: true);
      expect(calls.where((c) => c.method == 'zonedSchedule'), hasLength(1));
      expect(
        calls.where((c) => c.method == 'requestNotificationsPermission'),
        hasLength(1),
      );
      await store.extendSessionRetention(
        'scheduled',
        now: created.add(const Duration(days: 6, hours: 18)),
      );
      await service.sync(isVietnamese: true);
      expect(pending, hasLength(1));
      expect(pending.containsKey(oldId), false);
      await store.deleteSession('scheduled');
      await service.sync(isVietnamese: true);
      expect(pending, isEmpty);
    },
  );

  test('notification tap routes to Recent', () async {
    final service = RecentRetentionNotifications.forTesting();
    var opened = 0;
    service.onOpenRecent = () {
      opened++;
    };
    await service.sync(isVietnamese: false);
    final response = const StandardMethodCodec().encodeMethodCall(
      const MethodCall('didReceiveNotificationResponse', {
        'notificationResponseType': 0,
        'id': 1,
        'payload': 'recent:1',
      }),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(channel.name, response, (_) {});
    expect(opened, 1);
  });
}
