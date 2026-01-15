// lib/models/student_detail_model.dart
// Model mở rộng cho student với thông tin chi tiết

import 'student.dart';
import 'class_model.dart';
import 'semester_report.dart';

class StudentDetail {
  final Student student;
  final ClassModel? classInfo;
  final List<SemesterReport> reports;
  final List<AcademicWarning> academicWarnings;
  final List<CourseGrade> courseGrades;
  final Map<String, dynamic>
  _originalJson; // Lưu JSON gốc để truy xuất nested data

  StudentDetail({
    required this.student,
    this.classInfo,
    this.reports = const [],
    this.academicWarnings = const [],
    this.courseGrades = const [],
    Map<String, dynamic>? originalJson,
  }) : _originalJson = originalJson ?? {};

  factory StudentDetail.fromJson(Map<String, dynamic> json) {
    return StudentDetail(
      student: Student.fromJson(json),
      classInfo:
          json['class'] != null ? ClassModel.fromJson(json['class']) : null,
      reports:
          (json['semester_reports'] as List?)
              ?.map((e) => SemesterReport.fromJson(e))
              .toList() ??
          [],
      academicWarnings:
          (json['academic_warnings'] as List?)
              ?.map((e) => AcademicWarning.fromJson(e))
              .toList() ??
          [],
      courseGrades:
          (json['course_grades'] as List?)
              ?.map((e) => CourseGrade.fromJson(e))
              .toList() ??
          [],
      originalJson: json, // Lưu JSON gốc
    );
  }

  // Lấy báo cáo học kỳ gần nhất
  SemesterReport? get latestReport => reports.isNotEmpty ? reports.last : null;

  // Tính CPA từ báo cáo gần nhất
  double? get currentCpa10 => latestReport?.cpa10Scale;
  double? get currentCpa4 => latestReport?.cpa4Scale;

  // Tính GPA học kỳ gần nhất
  double? get currentGpa10 => latestReport?.gpa;
  double? get currentGpa4 => latestReport?.gpa4Scale;

  // Điểm rèn luyện gần nhất
  int? get currentTrainingPoint => latestReport?.trainingPointSummary;

  // Điểm CTXH gần nhất
  int? get currentSocialPoint => latestReport?.socialPointSummary;

  // Kết quả học tập gần nhất
  String? get currentOutcome => latestReport?.outcome;

  // Truy cập JSON gốc để lấy nested data
  Map<String, dynamic>? toJson() =>
      _originalJson.isNotEmpty ? _originalJson : null;
}

class AcademicWarning {
  final int warningId;
  final int studentId;
  final int advisorId;
  final int semesterId;
  final String title;
  final String content;
  final String? advice;
  final String createdAt;
  final Map<String, dynamic>? advisor;
  final Map<String, dynamic>? semester;

  AcademicWarning({
    required this.warningId,
    required this.studentId,
    required this.advisorId,
    required this.semesterId,
    required this.title,
    required this.content,
    this.advice,
    required this.createdAt,
    this.advisor,
    this.semester,
  });

  factory AcademicWarning.fromJson(Map<String, dynamic> json) {
    return AcademicWarning(
      warningId: json['warning_id'] ?? 0,
      studentId: json['student_id'] ?? 0,
      advisorId: json['advisor_id'] ?? 0,
      semesterId: json['semester_id'] ?? 0,
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      advice: json['advice'],
      createdAt: json['created_at'] ?? '',
      advisor: json['advisor'],
      semester: json['semester'],
    );
  }
}

class CourseGrade {
  final int gradeId;
  final int studentId;
  final int courseId;
  final int semesterId;
  final String gradeValue;
  final String gradeLetter;
  final String grade4Scale;
  final String status;
  final Map<String, dynamic>? course;
  final Map<String, dynamic>? semester;

  CourseGrade({
    required this.gradeId,
    required this.studentId,
    required this.courseId,
    required this.semesterId,
    required this.gradeValue,
    required this.gradeLetter,
    required this.grade4Scale,
    required this.status,
    this.course,
    this.semester,
  });

  factory CourseGrade.fromJson(Map<String, dynamic> json) {
    return CourseGrade(
      gradeId: json['grade_id'] ?? 0,
      studentId: json['student_id'] ?? 0,
      courseId: json['course_id'] ?? 0,
      semesterId: json['semester_id'] ?? 0,
      gradeValue: json['grade_value']?.toString() ?? '0',
      gradeLetter: json['grade_letter'] ?? '',
      grade4Scale: json['grade_4_scale']?.toString() ?? '0',
      status: json['status'] ?? '',
      course: json['course'],
      semester: json['semester'],
    );
  }

  double get gradeValueDouble => double.tryParse(gradeValue) ?? 0.0;
  double get grade4ScaleDouble => double.tryParse(grade4Scale) ?? 0.0;
}
