import 'package:flutter/foundation.dart';

import '../services/api_service.dart';
import '../models/points.dart';

class PointsProvider with ChangeNotifier {
  final ApiService _api = ApiService.instance;

  bool isLoading = false;
  String? error;

  // ✅ GIỮ NGUYÊN - Điểm của sinh viên cá nhân (dùng cho Student)
  StudentPointsSummary? _summary;
  StudentPointsSummary? get summary => _summary;

  // Tổng CTXH (không theo kỳ) - giữ tách biệt để không ghi đè _summary
  StudentPointsSummary? _socialSummary;
  StudentPointsSummary? get socialSummary => _socialSummary;

  // ✅ THÊM MỚI - Điểm tổng hợp lớp (dùng cho Advisor)
  ClassPointsSummary? _classSummary;
  ClassPointsSummary? get classSummary => _classSummary;

  // ✅ GIỮ NGUYÊN - Method hiện tại cho Student (backward compatible)
  Future<void> fetchPoints({int? semesterId}) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final qp = <String, dynamic>{};
      if (semesterId != null) qp['semester_id'] = semesterId;

      final resp = await _api.get('/student-points', query: qp);
      final data = resp['data'] ?? resp;

      if (data is Map<String, dynamic>) {
        _summary = StudentPointsSummary.fromJson({'data': data});
      } else {
        _summary = StudentPointsSummary.fromJson({'data': resp});
      }
    } catch (e) {
      error = e.toString();
      _summary = null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // ✅ THÊM MỚI - Method cho Advisor xem điểm sinh viên cụ thể
  Future<void> fetchStudentPoints({
    int? studentId, // Advisor cần truyền studentId
    int? semesterId, // Filter theo kỳ học (optional)
  }) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final resp = await _api.getStudentPoints(
        studentId: studentId,
        semesterId: semesterId,
      );

      _summary = StudentPointsSummary.fromJson(resp);
    } catch (e) {
      error = e.toString();
      _summary = null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Lấy tổng CTXH (không theo kỳ) cho 1 sinh viên — không ghi đè _summary
  Future<void> fetchStudentSocialTotal({int? studentId}) async {
    // Không bật isLoading chung để tránh ảnh hưởng UI đang hiển thị _summary
    error = null;
    try {
      final resp = await _api.getStudentPoints(
        studentId: studentId,
        semesterId: null,
      );

      _socialSummary = StudentPointsSummary.fromJson(resp);
    } catch (e) {
      error = e.toString();
      _socialSummary = null;
    }

    notifyListeners();
  }

  // ✅ THÊM MỚI - Method cho Advisor xem tổng hợp điểm cả lớp
  Future<void> fetchClassPointsSummary({
    required int classId,
    int? semesterId, // Filter theo kỳ học (optional)
  }) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final resp = await _api.getClassPointsSummary(
        classId: classId,
        semesterId: semesterId,
      );

      _classSummary = ClassPointsSummary.fromJson(resp);
    } catch (e) {
      error = e.toString();
      _classSummary = null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // ✅ THÊM MỚI - Submit point feedback
  Future<bool> submitPointFeedback({
    required int semesterId,
    required String content,
    String? attachmentPath,
  }) async {
    try {
      await _api.createPointFeedback(
        semesterId: semesterId,
        content: content,
        attachmentPath: attachmentPath,
      );
      return true;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ✅ THÊM MỚI - Get point feedbacks
  Future<dynamic> getPointFeedbacks({int? semesterId}) async {
    try {
      final qp = <String, dynamic>{};
      if (semesterId != null) qp['semester_id'] = semesterId;

      final resp = await _api.get('/point-feedbacks', query: qp);
      return resp;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      throw e;
    }
  }

  // ✅ THÊM MỚI - Get student grades and GPA
  Map<String, dynamic>? _gradesSummary;
  Map<String, dynamic>? get gradesSummary => _gradesSummary;

  Future<void> fetchMyGrades({int? semesterId}) async {
    try {
      final qp = <String, dynamic>{};
      if (semesterId != null) qp['semester_id'] = semesterId;

      final resp = await _api.get('/grades/my-grades', query: qp);

      if (resp['success'] == true && resp['data'] != null) {
        _gradesSummary = Map<String, dynamic>.from(resp['data']);
      } else {
        _gradesSummary = null;
      }

      notifyListeners();
    } catch (e) {
      error = e.toString();
      _gradesSummary = null;
      notifyListeners();
    }
  }

  // Helper methods to get GPA and credits
  double? get currentGPA {
    final grades = _gradesSummary?['grades'] as List?;
    if (grades == null || grades.isEmpty) return null;

    double totalGradePoints = 0;
    int totalCredits = 0;

    for (var grade in grades) {
      if (grade['status'] == 'passed' || grade['status'] == 'failed') {
        // Handle both string and number for grade_value/grade_10
        final gradeValue =
            _parseDouble(grade['grade_10'] ?? grade['grade_value']) ?? 0.0;
        final credits = _parseInt(grade['credits']) ?? 0;

        totalGradePoints += gradeValue * credits;
        totalCredits += credits;
      }
    }

    return totalCredits > 0 ? totalGradePoints / totalCredits : null;
  }

  int? get totalCredits {
    final summary = _gradesSummary?['summary'] as Map<String, dynamic>?;
    if (summary != null) {
      // Try to get from summary first
      final passedCredits = _parseInt(summary['passed_credits']);
      if (passedCredits != null && passedCredits > 0) {
        return passedCredits;
      }
    }

    final grades = _gradesSummary?['grades'] as List?;
    if (grades != null) {
      int credits = 0;
      for (var grade in grades) {
        if (grade['status'] == 'passed') {
          credits += _parseInt(grade['credits']) ?? 0;
        }
      }
      return credits > 0 ? credits : null;
    }

    return null;
  }

  // Helper methods to parse values safely
  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      try {
        return double.parse(value);
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      try {
        return int.parse(value);
      } catch (e) {
        try {
          return double.parse(value).toInt();
        } catch (e) {
          return null;
        }
      }
    }
    return null;
  }

  // ✅ GIỮ NGUYÊN - Clear method (cập nhật thêm _classSummary)
  void clear() {
    _summary = null;
    _classSummary = null;
    _socialSummary = null;
    _gradesSummary = null;
    error = null;
    notifyListeners();
  }
}
