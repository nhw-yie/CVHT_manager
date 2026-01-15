import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../models/user.dart';
import 'notification_service.dart';
import 'api_service.dart';

class FirebaseMessagingService {
  static FirebaseMessagingService? _instance;
  static FirebaseMessagingService get instance =>
      _instance ??= FirebaseMessagingService._();

  FirebaseMessagingService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  String? _fcmToken;
  bool _initialized = false;

  String? get fcmToken => _fcmToken;
  bool get isInitialized => _initialized;

  /// Initialize Firebase Messaging
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      // Request permission for iOS
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        if (kDebugMode) print('❌ User declined FCM permission');
        return;
      }

      if (kDebugMode)
        print('✅ FCM Permission granted: ${settings.authorizationStatus}');

      // Get FCM token
      _fcmToken = await _messaging.getToken();
      if (kDebugMode) print('🔑 FCM Token: $_fcmToken');

      // Send token to backend
      if (_fcmToken != null) {
        await _sendTokenToBackend(_fcmToken!);
      }

      // Listen for token refresh
      _messaging.onTokenRefresh.listen(_onTokenRefresh);

      // Setup message handlers
      _setupMessageHandlers();

      _initialized = true;
      if (kDebugMode) print('✅ Firebase Messaging initialized successfully');
    } catch (e) {
      if (kDebugMode) print('❌ Firebase Messaging initialization error: $e');
    }
  }

  /// Setup all message handlers
  void _setupMessageHandlers() {
    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle background message tap (app in background)
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessageTap);

    // Handle app launch from terminated state
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        if (kDebugMode)
          print('🚀 App launched from FCM message: ${message.data}');
        Future.delayed(const Duration(seconds: 2), () {
          _handleBackgroundMessageTap(message);
        });
      }
    });
  }

  /// Handle token refresh
  Future<void> _onTokenRefresh(String token) async {
    if (kDebugMode) print('🔄 FCM Token refreshed: $token');
    _fcmToken = token;
    await _sendTokenToBackend(token);
  }

  /// Send token to Laravel backend
  Future<void> _sendTokenToBackend(String token) async {
    try {
      await ApiService.instance.updateDeviceToken(token);
      if (kDebugMode) print('✅ FCM token sent to backend successfully');
    } catch (e) {
      if (kDebugMode) print('❌ Failed to send FCM token: $e');
    }
  }

  /// Handle messages when app is in foreground
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (kDebugMode) {
      print('📱 Foreground message received');
      print('Title: ${message.notification?.title}');
      print('Body: ${message.notification?.body}');
      print('Data: ${message.data}');
    }

    // Show local notification for foreground messages
    await NotificationService.instance.showNotification(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title:
          message.notification?.title ??
          message.data['title'] ??
          'Thông báo mới',
      body:
          message.notification?.body ??
          message.data['body'] ??
          'Bạn có thông báo mới từ CVHT',
      payload: jsonEncode(message.data),
      channelId: _getChannelId(message.data['type']),
    );
  }

  /// Handle message tap when app is in background or terminated
  Future<void> _handleBackgroundMessageTap(RemoteMessage message) async {
    if (kDebugMode) {
      print('🖱️ Background message tapped');
      print('Data: ${message.data}');
    }

    // Wait a bit to ensure app is fully loaded
    await Future.delayed(const Duration(milliseconds: 500));

    // Navigate based on message data
    _navigateBasedOnNotification(message.data);
  }

  /// Navigate to appropriate screen based on notification type
  void _navigateBasedOnNotification(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    final id =
        data['notification_id'] ??
        data['activity_id'] ??
        data['meeting_id'] ??
        data['id'];

    if (type == null || id == null) {
      if (kDebugMode) print('⚠️ Missing navigation data: type=$type, id=$id');
      return;
    }

    try {
      switch (type) {
        case 'notification':
          _navigateToNotification(id?.toString() ?? '');
          break;
        case 'activity':
          _navigateToActivity(id?.toString() ?? '');
          break;
        case 'meeting':
          _navigateToMeeting(id?.toString() ?? '');
          break;
        default:
          if (kDebugMode) print('❓ Unknown notification type: $type');
      }
    } catch (e) {
      if (kDebugMode) print('❌ Navigation error: $e');
    }
  }

  /// Navigation placeholder methods - implement based on your router setup
  void _navigateToNotification(String id) {
    // TODO: Navigate to notification detail screen
    // Example: context.go('/notifications/$id');
    if (kDebugMode) print('🔗 Navigate to notification: $id');
  }

  void _navigateToActivity(String id) {
    // TODO: Navigate to activity detail screen
    // Example: context.go('/activities/$id');
    if (kDebugMode) print('🔗 Navigate to activity: $id');
  }

  void _navigateToMeeting(String id) {
    // TODO: Navigate to meeting detail screen
    // Example: context.go('/meetings/$id');
    if (kDebugMode) print('🔗 Navigate to meeting: $id');
  }

  /// Get notification channel ID based on type
  String _getChannelId(String? type) {
    switch (type) {
      case 'activity':
        return 'activities';
      case 'meeting':
        return 'meetings';
      case 'warning':
        return 'warnings';
      default:
        return 'general';
    }
  }

  /// Subscribe to topic for class-specific notifications
  Future<void> subscribeToTopic(String topic) async {
    try {
      // Topic subscriptions not supported on web - handle server-side
      if (kIsWeb) {
        if (kDebugMode) print('⚠️ Topic subscription skipped on web: $topic');
        // TODO: Send topic subscription to backend for web clients
        return;
      }

      await _messaging.subscribeToTopic(topic);
      if (kDebugMode) print('✅ Subscribed to topic: $topic');
    } catch (e) {
      if (kDebugMode) print('❌ Failed to subscribe to topic $topic: $e');
    }
  }

  /// Unsubscribe from topic
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      // Topic subscriptions not supported on web - handle server-side
      if (kIsWeb) {
        if (kDebugMode) print('⚠️ Topic unsubscription skipped on web: $topic');
        // TODO: Send topic unsubscription to backend for web clients
        return;
      }

      await _messaging.unsubscribeFromTopic(topic);
      if (kDebugMode) print('✅ Unsubscribed from topic: $topic');
    } catch (e) {
      if (kDebugMode) print('❌ Failed to unsubscribe from topic $topic: $e');
    }
  }

  /// Subscribe to all relevant topics for current user
  Future<void> subscribeToUserTopics(User user) async {
    if (user.role == 'student') {
      await subscribeToTopic('students');
      if (user.classId != null) {
        await subscribeToTopic('class_${user.classId}');
      }
    } else if (user.role == 'advisor') {
      await subscribeToTopic('advisors');
    }
  }

  /// Unsubscribe from all user topics
  Future<void> unsubscribeFromUserTopics(User user) async {
    if (user.role == 'student') {
      await unsubscribeFromTopic('students');
      if (user.classId != null) {
        await unsubscribeFromTopic('class_${user.classId}');
      }
    } else if (user.role == 'advisor') {
      await unsubscribeFromTopic('advisors');
    }
  }

  /// Delete FCM token from backend and clean up
  Future<void> deleteFCMToken() async {
    if (_fcmToken != null) {
      try {
        await ApiService.instance.deleteDeviceToken(_fcmToken!);
        if (kDebugMode) print('✅ FCM token deleted from backend');
      } catch (e) {
        if (kDebugMode) print('❌ Failed to delete FCM token: $e');
      }
    }
    _fcmToken = null;
  }
}
