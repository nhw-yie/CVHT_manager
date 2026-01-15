// ...new file...
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../utils/error_handler.dart';
import '../services/notification_service.dart';
import '../services/meeting_service.dart';
import '../services/firebase_messaging_service.dart';
import '../models/meeting.dart';
import '../models/meeting_student.dart';
import '../models/meeting_feedback.dart';

class MeetingProvider extends ChangeNotifier {
  final MeetingService _service = MeetingService();

  List<Meeting> _meetings = [];
  List<Meeting> get meetings => List.unmodifiable(_meetings);

  Meeting? _selected;
  Meeting? get selected => _selected;

  List<MeetingStudent> _students = [];
  List<MeetingStudent> get students => List.unmodifiable(_students);

  List<MeetingFeedback> _feedbacks = [];
  List<MeetingFeedback> get feedbacks => List.unmodifiable(_feedbacks);

  bool _isLoading = false;
  bool _isDetailLoading = false;
  String? _error;

  MeetingProvider() {
    _setupRealTimeUpdates();
  }

  void _setupRealTimeUpdates() {
    // Register for real-time meeting updates
    // FCM will handle background notifications automatically
    if (kDebugMode) print('🔄 Real-time updates configured for meetings');
  }

  /// Refresh meetings without changing loading state (for real-time updates)
  Future<void> refreshMeetings() async {
    try {
      final resp = await _service.getMeetings();
      List<dynamic> data = resp['data'] ?? resp['meetings'] ?? [];
      _meetings = data.map((item) => Meeting.fromJson(item)).toList();

      if (kDebugMode) print('✅ Meetings refreshed: ${_meetings.length} items');
      notifyListeners();
    } catch (e) {
      if (kDebugMode) print('❌ Failed to refresh meetings: $e');
    }
  }

  // Guard to prevent re-entrant fetches and rate-limit repeated calls
  bool _isFetching = false;
  DateTime? _lastFetchTime;

  // Request cancellation support
  CancelToken? _currentFetchToken;

  // Polling for new meetings
  Timer? _meetingPollingTimer;
  List<int> _notifiedMeetingIds = [];

  bool get isLoading => _isLoading;
  bool get isDetailLoading => _isDetailLoading;
  String? get error => _error;

  /// Clear current error state
  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  /// Reset provider state
  void reset() {
    _meetings = [];
    _selected = null;
    _students = [];
    _feedbacks = [];
    _error = null;
    _isLoading = false;
    _isDetailLoading = false;
    _isFetching = false;
    _lastFetchTime = null;
    notifyListeners();
  }

  void startMeetingPolling() {
    _meetingPollingTimer?.cancel();
    _meetingPollingTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      _checkForNewMeetings();
    });
  }

  void stopMeetingPolling() {
    _meetingPollingTimer?.cancel();
    _meetingPollingTimer = null;
  }

  Future<void> _checkForNewMeetings() async {
    try {
      final oldMeetingIds = _meetings.map((m) => m.meetingId).toSet();
      await fetchMeetings();

      // Check for new meetings
      final newMeetings =
          _meetings
              .where(
                (m) =>
                    !oldMeetingIds.contains(m.meetingId) &&
                    !_notifiedMeetingIds.contains(m.meetingId),
              )
              .toList();

      for (final meeting in newMeetings) {
        await NotificationService.instance.showNotification(
          id: meeting.meetingId + 10000, // offset to avoid ID collision
          title: 'HỌp lớp mới',
          body: 'Cuộc họp "${meeting.title}" đã được tạo',
          payload: 'meeting:${meeting.meetingId}',
        );
        _notifiedMeetingIds.add(meeting.meetingId);
      }

      // Check for upcoming meetings (1 day before)
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final upcomingMeetings =
          _meetings.where((m) {
            if (m.meetingTime == null) return false;
            final meetingDate = m.meetingTime!;
            return meetingDate.isAfter(DateTime.now()) &&
                meetingDate.isBefore(tomorrow) &&
                !_notifiedMeetingIds.contains(m.meetingId + 20000);
          }).toList();

      for (final meeting in upcomingMeetings) {
        await NotificationService.instance.showNotification(
          id: meeting.meetingId + 20000, // different offset for reminders
          title: 'Nhắc nhở họp lớp',
          body: 'Cuộc họp "${meeting.title}" sẽ diễn ra vào ngày mai',
          payload: 'meeting:${meeting.meetingId}',
        );
        _notifiedMeetingIds.add(meeting.meetingId + 20000);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Meeting polling error: $e');
    }
  }

  Future<void> fetchMeetings({Map<String, dynamic>? query}) async {
    final now = DateTime.now();
    if (_isFetching) {
      if (kDebugMode)
        debugPrint('MeetingProvider.fetchMeetings skipped: already fetching');
      return;
    }
    if (_lastFetchTime != null &&
        now.difference(_lastFetchTime!).inSeconds < 3) {
      if (kDebugMode)
        debugPrint('MeetingProvider.fetchMeetings skipped: rate-limited');
      return;
    }

    // Cancel previous request if still in progress
    _currentFetchToken?.cancel('New request initiated');
    _currentFetchToken = CancelToken();

    // Clear any previous error before starting new request
    _error = null;
    _isFetching = true;
    _lastFetchTime = now;
    _isLoading = true;
    notifyListeners();
    try {
      if (kDebugMode) {
        print('🔍 Starting fetchMeetings with query: $query');
      }
      final resp = await _service.getMeetings(
        query: query,
        cancelToken: _currentFetchToken,
      );

      // Check if request was cancelled
      if (_currentFetchToken?.isCancelled == true) {
        if (kDebugMode) print('📤 Request was cancelled');
        return;
      }
      if (kDebugMode) {
        print('📥 Got response from service: ${resp.runtimeType}');
        print('📥 Response keys: ${resp.keys.toList()}');
        print('📥 Raw response: $resp');
      }
      final data = resp['data'] ?? resp;
      if (kDebugMode) {
        print('📊 Extracted data: ${data.runtimeType}');
        print('📊 Data content: $data');
      }
      List<Meeting> parsed = [];
      if (data is List) {
        if (kDebugMode) print('✅ Data is List, parsing ${data.length} items');
        parsed =
            data
                .map((e) => Meeting.fromJson(e as Map<String, dynamic>))
                .toList();
      } else if (data is Map && data['data'] is List) {
        if (kDebugMode)
          print(
            '✅ Data is Map with data List, parsing ${(data['data'] as List).length} items',
          );
        parsed =
            (data['data'] as List)
                .map((e) => Meeting.fromJson(e as Map<String, dynamic>))
                .toList();
      } else {
        if (kDebugMode)
          print('❌ Data format not recognized: ${data.runtimeType}');
        parsed = [];
      }

      // detect newly created meetings
      final existingIds = _meetings.map((m) => m.meetingId).toSet();
      final newOnes =
          parsed.where((m) => !existingIds.contains(m.meetingId)).toList();
      if (newOnes.isNotEmpty) {
        final first = newOnes.first;
        await NotificationService.instance.showNotification(
          id: first.meetingId,
          title: 'Cuộc họp mới',
          body: first.title,
          payload: 'meeting:${first.meetingId}',
        );
      }

      _meetings = parsed;
      if (kDebugMode) {
        print('✅ Meetings loaded successfully: ${_meetings.length}');
        for (int i = 0; i < _meetings.length && i < 3; i++) {
          final meeting = _meetings[i];
          print(
            '📋 Meeting $i: ID=${meeting.meetingId}, Title=${meeting.title}',
          );
        }
      }
    } catch (e) {
      // Skip error handling if request was cancelled
      if (e is DioException && e.type == DioExceptionType.cancel) {
        if (kDebugMode) print('📤 Request cancelled, skipping error handling');
        return;
      }

      // Provide friendly message for timeout/network issues
      if (e is ApiException &&
          (e.message.toLowerCase().contains('timeout') ||
              e.message.toLowerCase().contains('timed out'))) {
        _error =
            'Kết nối tới máy chủ chậm. Vui lòng thử lại hoặc kiểm tra kết nối mạng.';
      } else if (e.toString().toLowerCase().contains('timeout') ||
          e.toString().toLowerCase().contains('timed out')) {
        _error =
            'Kết nối tới máy chủ chậm. Vui lòng thử lại hoặc kiểm tra kết nối mạng.';
      } else if (e is ApiException && e.statusCode != null) {
        // Handle specific status codes more gracefully
        switch (e.statusCode!) {
          case 401:
            _error = 'Phiên đã hết hạn. Vui lòng đăng nhập lại.';
            break;
          case 403:
            _error = 'Bạn không có quyền truy cập danh sách cuộc họp.';
            break;
          case 429:
            _error = 'Quá nhiều yêu cầu. Vui lòng chờ một chút rồi thử lại.';
            break;
          case 500:
            _error = 'Lỗi máy chủ. Vui lòng thử lại sau.';
            break;
          default:
            _error =
                e.message.isNotEmpty
                    ? e.message
                    : 'Có lỗi xảy ra khi tải cuộc họp.';
        }
      } else {
        _error = 'Lỗi khi tải cuộc họp: ${e.toString()}';
      }
      if (kDebugMode) {
        print('❌ MeetingProvider.fetchMeetings error: $e');
        print('❌ Error type: ${e.runtimeType}');
      }
    } finally {
      _isFetching = false;
      _isLoading = false;
      _currentFetchToken = null;
      notifyListeners();
    }
  }

  Future<void> fetchDetail(int meetingId) async {
    _isDetailLoading = true;
    _error = null;
    notifyListeners();
    try {
      final resp = await _service.getMeetingDetail(meetingId);
      final data = resp['data'] ?? resp;
      if (data is Map<String, dynamic>) {
        _selected = Meeting.fromJson(data);
      } else {
        _selected = null;
      }
    } catch (e) {
      _error = e.toString();
      _selected = null;
      if (kDebugMode) debugPrint('MeetingProvider.fetchDetail error: $e');
    } finally {
      _isDetailLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createMeeting(Map<String, dynamic> payload) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.createMeeting(payload);
      // optional: refresh list
      await fetchMeetings();
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.createMeeting error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateMeeting(
    int meetingId,
    Map<String, dynamic> payload,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.updateMeeting(meetingId, payload);
      await fetchDetail(meetingId);
      await fetchMeetings();
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.updateMeeting error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteMeeting(int meetingId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.deleteMeeting(meetingId);
      _meetings.removeWhere((m) => m.meetingId == meetingId);
      if (_selected?.meetingId == meetingId) _selected = null;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.deleteMeeting error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchStudents(int meetingId) async {
    _isDetailLoading = true;
    _error = null;
    notifyListeners();
    try {
      final resp = await _service.getMeetingStudents(meetingId);
      final data = resp['data'] ?? resp;
      if (data is List) {
        _students =
            data
                .map((e) => MeetingStudent.fromJson(e as Map<String, dynamic>))
                .toList();
      } else if (data is Map && data['data'] is List) {
        _students =
            (data['data'] as List)
                .map((e) => MeetingStudent.fromJson(e as Map<String, dynamic>))
                .toList();
      } else {
        _students = [];
      }
    } catch (e) {
      _error = e.toString();
      _students = [];
      if (kDebugMode) debugPrint('MeetingProvider.fetchStudents error: $e');
    } finally {
      _isDetailLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addStudent(int meetingId, Map<String, dynamic> payload) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.addStudentToMeeting(meetingId, payload);
      await fetchStudents(meetingId);
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.addStudent error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> removeStudent(int meetingId, int studentId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.removeStudentFromMeeting(meetingId, studentId);
      _students.removeWhere((s) => s.studentId == studentId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.removeStudent error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> submitFeedback(
    int meetingId,
    Map<String, dynamic> payload,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.submitFeedback(meetingId, payload);
      await fetchFeedbacks(meetingId);
      return true;
    } catch (e) {
      _error = e.toString();
      if (kDebugMode) debugPrint('MeetingProvider.submitFeedback error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchFeedbacks(int meetingId) async {
    _isDetailLoading = true;
    _error = null;
    notifyListeners();
    try {
      final resp = await _service.getFeedbacks(meetingId);
      final data = resp['data'] ?? resp;
      if (data is List) {
        _feedbacks =
            data
                .map((e) => MeetingFeedback.fromJson(e as Map<String, dynamic>))
                .toList();
      } else if (data is Map && data['data'] is List) {
        _feedbacks =
            (data['data'] as List)
                .map((e) => MeetingFeedback.fromJson(e as Map<String, dynamic>))
                .toList();
      } else {
        _feedbacks = [];
      }
    } catch (e) {
      _error = e.toString();
      _feedbacks = [];
      if (kDebugMode) debugPrint('MeetingProvider.fetchFeedbacks error: $e');
    } finally {
      _isDetailLoading = false;
      notifyListeners();
    }
  }


}
// ...new file...