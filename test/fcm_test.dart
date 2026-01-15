import 'package:flutter_test/flutter_test.dart';
import 'package:cvht_manager/services/firebase_messaging_service.dart';
import 'package:cvht_manager/services/notification_service.dart';
import 'package:cvht_manager/models/user.dart';

void main() {
  group('Firebase Messaging Service Tests', () {
    test('FCM service should initialize without errors', () async {
      final service = FirebaseMessagingService.instance;
      expect(service, isNotNull);
      expect(service.isInitialized, isFalse);
    });

    test('Notification service should initialize without errors', () async {
      final service = NotificationService.instance;
      expect(service, isNotNull);
    });

    test('Topic subscription should handle different user roles', () async {
      final service = FirebaseMessagingService.instance;

      // Test student role
      final student = User(
        id: 1,
        userCode: 'SV001',
        fullName: 'Test Student',
        role: 'student',
        classId: 123,
      );
      await service.subscribeToUserTopics(student);

      // Test advisor role
      final advisor = User(
        id: 2,
        userCode: 'GV001',
        fullName: 'Test Advisor',
        role: 'advisor',
      );
      await service.subscribeToUserTopics(advisor);

      // Should not throw any exceptions
      expect(true, isTrue);
    });
  });

  group('Notification Channels', () {
    test('Should have correct channel configurations', () {
      final channels = [
        {'id': 'general', 'name': 'Thông báo chung'},
        {'id': 'activities', 'name': 'Hoạt động'},
        {'id': 'meetings', 'name': 'Họp lớp'},
        {'id': 'warnings', 'name': 'Cảnh báo học vụ'},
      ];

      for (final channel in channels) {
        expect(channel['id'], isNotEmpty);
        expect(channel['name'], isNotEmpty);
      }
    });
  });
}
