import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

enum _Channel { emergency, insight, device }

class NotificationService {
  NotificationService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  /// Local notifications are an Android/iOS feature. The browser has no
  /// equivalent, so every call becomes a no-op there.
  bool get isSupported => !kIsWeb;

  static const AndroidNotificationDetails _emergencyDetails =
      AndroidNotificationDetails(
    'eldercare_emergency',
    'Emergency alerts',
    channelDescription: 'SOS and possible-fall alerts from the Eldercare device.',
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.alarm,
    visibility: NotificationVisibility.public,
    enableVibration: true,
    playSound: true,
    fullScreenIntent: true,
    ticker: 'Eldercare emergency alert',
  );

  static const AndroidNotificationDetails _insightDetails =
      AndroidNotificationDetails(
    'eldercare_insights',
    'Health insights',
    channelDescription: 'Educational health insights and reminders.',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    category: AndroidNotificationCategory.reminder,
  );

  static const AndroidNotificationDetails _deviceDetails =
      AndroidNotificationDetails(
    'eldercare_device',
    'Device status',
    channelDescription: 'Connection and battery-style status messages.',
    importance: Importance.low,
    priority: Priority.low,
  );

  Future<void> initialize({
    void Function(String? payload)? onTap,
  }) async {
    if (!isSupported) return;
    const AndroidInitializationSettings android =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const InitializationSettings settings =
        InitializationSettings(android: android, iOS: ios);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        onTap?.call(response.payload);
      },
    );

    final AndroidFlutterLocalNotificationsPlugin? androidImpl =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        'eldercare_emergency',
        'Emergency alerts',
        description: 'SOS and possible-fall alerts from the Eldercare device.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
    _ready = true;
  }

  AndroidNotificationDetails _detailsFor(_Channel channel) {
    switch (channel) {
      case _Channel.emergency:
        return _emergencyDetails;
      case _Channel.insight:
        return _insightDetails;
      case _Channel.device:
        return _deviceDetails;
    }
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    _Channel channel = _Channel.device,
  }) async {
    if (!_ready || !isSupported) return;
    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: _detailsFor(channel),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> showEmergency({required String title, required String body}) {
    return show(
      id: 1001,
      title: title,
      body: body,
      channel: _Channel.emergency,
    );
  }

  Future<void> showInsight({required String title, required String body}) {
    return show(id: 2001, title: title, body: body, channel: _Channel.insight);
  }

  Future<void> showDevice({required String title, required String body}) {
    return show(id: 3001, title: title, body: body, channel: _Channel.device);
  }

  Future<void> cancel(int id) async {
    if (!_ready || !isSupported) return;
    await _plugin.cancel(id);
  }

  Future<void> cancelAll() async {
    if (!_ready || !isSupported) return;
    await _plugin.cancelAll();
  }
}
