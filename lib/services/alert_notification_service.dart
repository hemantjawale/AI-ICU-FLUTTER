import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';

/// Handles the high-risk patient alert sound, haptic feedback, and local notifications for doctors.
class AlertNotificationService {
  static final AlertNotificationService _instance =
      AlertNotificationService._internal();
  factory AlertNotificationService() => _instance;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  AlertNotificationService._internal() {
    _initNotifications();
  }

  Timer? _beepTimer;
  bool _isAlerting = false;

  Future<void> _initNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _notificationsPlugin.initialize(initSettings);
  }

  /// Show a local push notification in the mobile dropdown
  Future<void> showNotification(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      'icu_high_priority',
      'High Priority Alerts',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
    
    await _notificationsPlugin.show(
      DateTime.now().millisecond,
      title,
      body,
      details,
    );
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Start a repeating HIGH-priority alert with system beep + haptic + push notification.
  Future<void> startHighRiskAlert({String? title, String? body}) async {
    if (_isAlerting) return;
    _isAlerting = true;
    
    if (title != null && body != null) {
      await showNotification(title, body);
    }
    
    await _playHighBeep();
    _beepTimer = Timer.periodic(const Duration(milliseconds: 4000), (_) async {
      if (_isAlerting) await _playHighBeep();
    });
  }

  /// Single soft chime for MEDIUM-priority notifications.
  Future<void> playMediumAlert() async {
    try {
      await HapticFeedback.mediumImpact();
      FlutterRingtonePlayer().playNotification();
    } catch (_) {}
  }

  /// Stop all repeating alerts (call when doctor acknowledges).
  Future<void> stopAlert() async {
    _isAlerting = false;
    _beepTimer?.cancel();
    _beepTimer = null;
    FlutterRingtonePlayer().stop();
  }

  bool get isAlerting => _isAlerting;

  void dispose() {
    stopAlert();
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  /// Hardware-level loud alarm sound + heavy vibration
  Future<void> _playHighBeep() async {
    try {
      await HapticFeedback.heavyImpact();
      // Plays the very loud built-in system ALARM sound at high volume
      FlutterRingtonePlayer().playAlarm(
        volume: 1.0, 
        looping: false, 
        asAlarm: true,
      );
    } catch (_) {
      try {
        await HapticFeedback.vibrate();
      } catch (_) {}
    }
  }
}
