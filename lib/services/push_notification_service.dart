import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service that listens to a Supabase 'push_notifications' table in real-time.
/// When a new row is inserted from the web admin panel, it fires a local
/// push notification on the phone so the user sees the popup immediately.
class PushNotificationService {
  static final PushNotificationService _instance =
      PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  RealtimeChannel? _channel;
  bool _isInitialized = false;

  // Stream controller so the app can also react in-app
  final StreamController<Map<String, dynamic>> _notificationController =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Stream of incoming notifications for in-app listeners
  Stream<Map<String, dynamic>> get onNotification =>
      _notificationController.stream;

  /// Initialize the service — call once at app startup
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    // Init local notifications plugin
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings =
        InitializationSettings(android: androidInit, iOS: iosInit);

    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Request notification permission on Android 13+
    await _requestPermissions();

    // Subscribe to Supabase realtime channel
    _subscribeToNotifications();
  }

  /// Request notification permissions (Android 13+ / iOS)
  Future<void> _requestPermissions() async {
    final androidPlugin =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
    }

    final iosPlugin =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (iosPlugin != null) {
      await iosPlugin.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
  }

  /// Subscribe to the 'push_notifications' table via Supabase Realtime
  void _subscribeToNotifications() {
    final supabase = Supabase.instance.client;

    _channel = supabase
        .channel('push_notifications_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'push_notifications',
          callback: (payload) {
            final newRecord = payload.newRecord;
            debugPrint(
                '🔔 New push notification received: ${newRecord['title']}');
            _handleIncomingNotification(newRecord);
          },
        )
        .subscribe();

    debugPrint('✅ Subscribed to push_notifications realtime channel');
  }

  /// Handle the incoming notification data
  Future<void> _handleIncomingNotification(
      Map<String, dynamic> record) async {
    final String title = record['title'] ?? 'ICU Alert';
    final String body = record['body'] ?? '';
    final String priority = record['priority'] ?? 'normal';
    final String? targetRole = record['target_role'];

    // Emit to in-app stream
    _notificationController.add(record);

    // Show local push notification
    await _showPushNotification(
      title: title,
      body: body,
      priority: priority,
      payload: record['id']?.toString(),
    );

    // If high priority, also vibrate
    if (priority == 'critical' || priority == 'high') {
      try {
        await HapticFeedback.heavyImpact();
      } catch (_) {}
    }
  }

  /// Display a system push notification
  Future<void> _showPushNotification({
    required String title,
    required String body,
    String priority = 'normal',
    String? payload,
  }) async {
    // Choose notification style based on priority
    final Importance importance;
    final Priority notifPriority;
    final String channelId;
    final String channelName;

    switch (priority) {
      case 'critical':
        importance = Importance.max;
        notifPriority = Priority.max;
        channelId = 'icu_critical';
        channelName = 'Critical Alerts';
        break;
      case 'high':
        importance = Importance.high;
        notifPriority = Priority.high;
        channelId = 'icu_high';
        channelName = 'High Priority';
        break;
      case 'low':
        importance = Importance.low;
        notifPriority = Priority.low;
        channelId = 'icu_low';
        channelName = 'Low Priority';
        break;
      default:
        importance = Importance.defaultImportance;
        notifPriority = Priority.defaultPriority;
        channelId = 'icu_normal';
        channelName = 'Notifications';
    }

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      importance: importance,
      priority: notifPriority,
      showWhen: true,
      enableVibration: priority == 'critical' || priority == 'high',
      playSound: true,
      styleInformation: BigTextStyleInformation(body),
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Use timestamp-based unique ID
    final notifId = DateTime.now().millisecondsSinceEpoch.remainder(100000);

    await _notificationsPlugin.show(
      notifId,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Handle notification tap
  void _onNotificationTap(NotificationResponse response) {
    debugPrint('📲 Notification tapped: ${response.payload}');
    // You can navigate to a specific screen here if needed
  }

  /// Send a notification from the app itself (for testing)
  Future<void> sendNotification({
    required String title,
    required String body,
    String priority = 'normal',
    String? targetRole,
  }) async {
    final supabase = Supabase.instance.client;
    await supabase.from('push_notifications').insert({
      'title': title,
      'body': body,
      'priority': priority,
      'target_role': targetRole,
      'sent_by': supabase.auth.currentUser?.email ?? 'system',
    });
  }

  /// Clean up
  void dispose() {
    _channel?.unsubscribe();
    _notificationController.close();
    _isInitialized = false;
  }
}
