import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Simple local notification wrapper using `flutter_local_notifications`.
///
/// Note: add `flutter_local_notifications: ^12.0.4` (or latest) to `pubspec.yaml`
/// and run `flutter pub get`. On iOS you must request permissions in AppDelegate
/// and for Android ensure proper notification channel configuration (handled here).
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    // Skip initialization on web platform
    if (kIsWeb) {
      _initialized = true;
      if (kDebugMode) print('🌐 Notification service skipped on web');
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    await _createNotificationChannels();
    _initialized = true;

    if (kDebugMode) print('✅ Local Notifications initialized');
  }

  /// Create notification channels for Android
  Future<void> _createNotificationChannels() async {
    const channels = [
      AndroidNotificationChannel(
        'general',
        'Thông báo chung',
        description: 'Thông báo chung từ CVHT',
        importance: Importance.high,
      ),
      AndroidNotificationChannel(
        'activities',
        'Hoạt động',
        description: 'Thông báo về hoạt động mới',
        importance: Importance.high,
      ),
      AndroidNotificationChannel(
        'meetings',
        'Hỏp lớp',
        description: 'Thông báo về cuộc hỏp lớp',
        importance: Importance.max,
      ),
      AndroidNotificationChannel(
        'warnings',
        'Cảnh báo học vụ',
        description: 'Cảnh báo học vụ quan trọng',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    ];

    for (final channel in channels) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    }
  }

  /// Handle notification tap
  Future<void> _onNotificationTap(NotificationResponse response) async {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      if (kDebugMode) print('🖱️ Local notification tapped: $data');

      // Handle navigation based on payload
      _handleNotificationNavigation(data);
    } catch (e) {
      if (kDebugMode) print('❌ Error handling notification tap: $e');
    }
  }

  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final type = data['type'];
    final id =
        data['notification_id'] ??
        data['activity_id'] ??
        data['meeting_id'] ??
        data['id'];

    if (type != null && id != null) {
      // TODO: Implement navigation logic
      if (kDebugMode) print('🔗 Navigate to $type with id: $id');
    }
  }

  String _getChannelName(String channelId) {
    switch (channelId) {
      case 'activities':
        return 'Hoạt động';
      case 'meetings':
        return 'Hỏp lớp';
      case 'warnings':
        return 'Cảnh báo học vụ';
      case 'general':
      default:
        return 'Thông báo chung';
    }
  }

  String _getChannelDescription(String channelId) {
    switch (channelId) {
      case 'activities':
        return 'Thông báo về hoạt động và phong trào mới';
      case 'meetings':
        return 'Thông báo về cuộc hỏp lớp';
      case 'warnings':
        return 'Cảnh báo học vụ và các thông báo quan trọng';
      case 'general':
      default:
        return 'Thông báo chung từ hệ thống CVHT';
    }
  }

  /// Show notification with custom channel
  Future<void> showNotification({
    required int id,
    required String title,
    String? body,
    String? payload,
    String channelId = 'general',
  }) async {
    // Skip notifications on web
    if (kIsWeb) {
      if (kDebugMode) print('🌐 Web notification: $title - $body');
      return;
    }

    try {
      await init();

      final androidDetails = AndroidNotificationDetails(
        channelId,
        _getChannelName(channelId),
        channelDescription: _getChannelDescription(channelId),
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'CVHT Manager',
        icon: '@mipmap/ic_launcher',
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        styleInformation: BigTextStyleInformation(
          body ?? '',
          htmlFormatBigText: true,
          contentTitle: title,
          htmlFormatContentTitle: true,
        ),
        color: const Color(0xFF2196F3),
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

      await _plugin.show(id, title, body, details, payload: payload);
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to show local notification: $e');
    }
  }
}
