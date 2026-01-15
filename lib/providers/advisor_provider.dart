// Provider for Advisor-related data (advisor detail, classes)
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../models/models.dart';

class AdvisorProvider with ChangeNotifier {
  final ApiService _api = ApiService.instance;

  Advisor? _selectedAdvisor;
  List<ClassModel> _classesOfAdvisor = [];
  Map<String, dynamic>? _statistics;
  Map<String, dynamic>? _pointFeedbacks;

  bool isLoading = false;
  String? error;

  Advisor? get selectedAdvisor => _selectedAdvisor;
  List<ClassModel> get classesOfAdvisor => List.unmodifiable(_classesOfAdvisor);
  Map<String, dynamic>? get statistics => _statistics;
  Map<String, dynamic>? get pointFeedbacks => _pointFeedbacks;

  /// Indicates whether any advisor-related data has been loaded
  bool get hasData {
    final hasStats = _statistics != null && _statistics!.isNotEmpty;
    final hasPF = _pointFeedbacks != null && _pointFeedbacks!.isNotEmpty;
    return hasStats ||
        hasPF ||
        _selectedAdvisor != null ||
        _classesOfAdvisor.isNotEmpty;
  }

  /// Fetch advisor detail by id
  Future<void> fetchAdvisorDetail(int advisorId) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final resp = await _api.get('/advisors/$advisorId');
      dynamic data = resp['data'] ?? resp;

      if (data is Map<String, dynamic>) {
        _selectedAdvisor = Advisor.fromJson(data);
      } else if (data is Map && data['advisor'] != null) {
        _selectedAdvisor = Advisor.fromJson(
          Map<String, dynamic>.from(data['advisor']),
        );
      }

      // Nếu advisor có unitId nhưng không có unit data, có thể fetch riêng
      if (_selectedAdvisor != null &&
          _selectedAdvisor!.unitId != null &&
          _selectedAdvisor!.unit == null) {
        // Có thể thêm call API để lấy unit detail nếu API hỗ trợ
        // await _fetchUnitDetail(_selectedAdvisor!.unitId!);
      }
    } catch (e) {
      error = e.toString();
      _selectedAdvisor = null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Fetch classes that this advisor is responsible for
  Future<void> fetchAdvisorClasses(int advisorId) async {
    try {
      final resp = await _api.get('/advisors/$advisorId/classes');
      dynamic data = resp['data'] ?? [];
      if (data is! List) data = [];

      final listData = List<dynamic>.from(data);
      _classesOfAdvisor =
          listData.map<ClassModel>((e) {
            final m =
                e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e);
            return ClassModel.fromJson(m);
          }).toList();
    } catch (e) {
      error = e.toString();
      _classesOfAdvisor = [];
    } finally {
      notifyListeners();
    }
  }

  /// Update advisor data
  Future<bool> updateAdvisor(
    int advisorId,
    Map<String, dynamic> payload,
  ) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      await _api.put('/advisors/$advisorId', payload);
      await fetchAdvisorDetail(advisorId);
      return true;
    } catch (e) {
      error = e.toString();
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void clearSelected() {
    _selectedAdvisor = null;
    _classesOfAdvisor = [];
    _statistics = null;
    _pointFeedbacks = null;
    notifyListeners();
  }

  // Get advisor statistics
  Future<void> fetchStatistics(int advisorId) async {
    try {
      final resp = await _api.get('/advisors/$advisorId/statistics');
      if (resp['success'] == true) {
        _statistics = resp['data'];
      }
      notifyListeners();
    } catch (e) {
      error = 'Lỗi tải thống kê: $e';
      notifyListeners();
    }
  }

  // Get point feedbacks overview
  Future<void> fetchPointFeedbacksOverview() async {
    try {
      final resp = await _api.get('/point-feedbacks/statistics/overview');
      if (resp['success'] == true) {
        _pointFeedbacks = resp['data'];
      }
      notifyListeners();
    } catch (e) {
      error = 'Lỗi tải phản hồi điểm: $e';
      notifyListeners();
    }
  }

  // Calculated getters for dashboard
  int get totalStudents {
    final statValue = _statistics?['total_students'];
    if (statValue != null) {
      return (statValue as num).toInt();
    }
    // If no statistics available, return 0 since ClassModel doesn't have student info
    return 0;
  }

  double get averageGPA {
    return (_statistics?['average_gpa'] as num?)?.toDouble() ?? 0.0;
  }

  int get academicWarnings {
    final value = _statistics?['academic_warnings'];
    return value != null ? (value as num).toInt() : 0;
  }

  int get pendingFeedbacks {
    final value = _pointFeedbacks?['pending'];
    return value != null ? (value as num).toInt() : 0;
  }

  int get totalActivities {
    final value = _statistics?['total_activities'];
    return value != null ? (value as num).toInt() : 0;
  }

  int get totalMeetings {
    final value = _statistics?['total_meetings'];
    return value != null ? (value as num).toInt() : 0;
  }

  int get totalNotifications {
    final value = _statistics?['total_notifications'];
    return value != null ? (value as num).toInt() : 0;
  }

  int get totalClasses {
    final value = _statistics?['total_classes'];
    return value != null ? (value as num).toInt() : _classesOfAdvisor.length;
  }

  // Tasks that need attention
  List<Map<String, dynamic>> get pendingTasks {
    final tasks = <Map<String, dynamic>>[];

    final pendingCount = pendingFeedbacks;
    if (pendingCount > 0) {
      tasks.add({
        'title': 'Phản hồi điểm chờ duyệt',
        'count': pendingCount,
        'route': '/advisor/point-feedbacks',
      });
    }

    final warningsCount = academicWarnings;
    if (warningsCount > 0) {
      tasks.add({
        'title': 'Sinh viên cảnh cáo học vụ',
        'count': warningsCount,
        'route': '/advisor/students',
      });
    }

    // Add default tasks if no pending items
    if (tasks.isEmpty) {
      tasks.addAll([
        {
          'title': 'Xem hoạt động',
          'count': totalActivities,
          'route': '/advisor/activities/manage',
        },
        {
          'title': 'Quản lý lớp học',
          'count': totalClasses,
          'route': '/advisor/students',
        },
        {
          'title': 'Họp lớp',
          'count': totalMeetings,
          'route': '/advisor/meetings',
        },
      ]);
    }

    return tasks;
  }
}
