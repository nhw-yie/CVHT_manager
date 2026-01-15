import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'dart:developer' as developer;
import '../../../constants/app_colors.dart';
import '../../../services/api_service.dart';
import '../../../utils/error_handler.dart';
import '../../../models/student.dart';
import '../../../models/semester_report.dart';
import '../../../providers/monitoring_notes_provider.dart';
import '../../../providers/point_feedback_provider.dart';
import '../../../providers/points_provider.dart';
import '../../../providers/semester_provider.dart';

/// Student Detail Screen for Advisors
class StudentDetailScreen extends StatefulWidget {
  final int studentId;

  const StudentDetailScreen({Key? key, required this.studentId})
    : super(key: key);

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _api = ApiService.instance;

  bool _isLoading = true;
  String? _errorMessage;
  int? _selectedSemesterId;

  // Data from API response
  Student? _student;
  Map<String, dynamic>? _classInfo;
  Map<String, dynamic>? _advisorInfo;
  Map<String, dynamic>? _facultyInfo;
  List<SemesterReport> _semesterReports = [];
  List<Map<String, dynamic>> _academicWarnings = [];
  List<Map<String, dynamic>> _courseGrades = [];

  @override
  void initState() {
    super.initState();
    debugPrint('StudentDetailScreen.initState studentId=${widget.studentId}');
    _tabController = TabController(length: 5, vsync: this);
    developer.log(
      'StudentDetail: invoking _loadStudentDetail from initState',
      name: 'StudentDetail',
    );
    _loadStudentDetail();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final notes = Provider.of<MonitoringNotesProvider>(
          context,
          listen: false,
        );
        final feedbacks = Provider.of<PointFeedbackProvider>(
          context,
          listen: false,
        );
        notes.fetchNotes(studentId: widget.studentId);
        feedbacks.fetchFeedbacks(studentId: widget.studentId);
      } catch (e, s) {
        developer.log(
          'Failed to fetch monitoring notes/feedbacks',
          error: e,
          stackTrace: s,
          name: 'StudentDetail',
        );
      }
    });
  }

  Future<void> _loadStudentDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final resp = await _api.getStudentById(widget.studentId);
      print(widget.studentId);
      final data = resp['data'] ?? resp;
      if (data is Map<String, dynamic>) {
        // Parse student info
        _student = Student.fromJson(data);
        developer.log('StudentDetail: parsed student', name: 'StudentDetail');
        developer.log(_student.toString(), name: 'StudentDetail');

        // Parse class info
        _classInfo = data['class'] as Map<String, dynamic>?;
        _advisorInfo = _classInfo?['advisor'] as Map<String, dynamic>?;
        _facultyInfo = _classInfo?['faculty'] as Map<String, dynamic>?;

        // Parse semester reports
        final reportsData = data['semester_reports'] as List?;
        if (reportsData != null) {
          _semesterReports =
              reportsData
                  .map(
                    (r) => SemesterReport.fromJson(r as Map<String, dynamic>),
                  )
                  .toList();
          // choose latest semester (max semesterId) as default
          if (_semesterReports.isNotEmpty) {
            _selectedSemesterId = _semesterReports
                .map((r) => r.semesterId)
                .reduce((a, b) => a > b ? a : b);
          }
        }

        // Parse academic warnings
        final warningsData = data['academic_warnings'] as List?;
        if (warningsData != null) {
          _academicWarnings =
              warningsData.map((w) => w as Map<String, dynamic>).toList();
        }

        // Parse course grades
        final gradesData = data['course_grades'] as List?;
        if (gradesData != null) {
          _courseGrades =
              gradesData.map((g) => g as Map<String, dynamic>).toList();
        }
      }
    } catch (e, s) {
      developer.log(
        'StudentDetail: error loading detail',
        error: e,
        stackTrace: s,
        name: 'StudentDetail',
      );
      _errorMessage = ErrorHandler.mapToMessage(e);
    } finally {
      // After loading student detail, load points for selected semester
      if (mounted && _selectedSemesterId != null) {
        try {
          final pointsProv = Provider.of<PointsProvider>(
            context,
            listen: false,
          );
          await pointsProv.fetchStudentPoints(
            studentId: widget.studentId,
            semesterId: _selectedSemesterId,
          );
          await pointsProv.fetchStudentSocialTotal(studentId: widget.studentId);
        } catch (e) {
          developer.log(
            'Failed to load student points: $e',
            name: 'StudentDetail',
          );
        }
      }
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notesProv = Provider.of<MonitoringNotesProvider>(context);

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết sinh viên')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết sinh viên')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!),
              TextButton(
                onPressed: _loadStudentDetail,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder:
            (context, inner) => [
              SliverAppBar(
                pinned: true,
                expandedHeight: 220,
                title: Text(_student?.fullName ?? 'Sinh viên'),
                actions: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () {}),
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline),
                    onPressed:
                        _student == null
                            ? null
                            : () {
                              final sid = _student!.studentId;
                              context.push(
                                '/advisor/chat/$sid',
                                extra: {
                                  'studentName': _student!.fullName,
                                  'studentCode': _student!.userCode,
                                  'className': _classInfo?['class_name'] ?? '',
                                },
                              );
                            },
                  ),
                  PopupMenuButton<String>(
                    onSelected: (_) {},
                    itemBuilder:
                        (_) => const [
                          PopupMenuItem(
                            value: 'email',
                            child: Text('Gửi email'),
                          ),
                          PopupMenuItem(
                            value: 'call',
                            child: Text('Gọi điện thoại'),
                          ),
                        ],
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background:
                      _student?.avatarUrl != null
                          ? Image.network(
                            ApiService.baseUrl.replaceAll('/api', '') +
                                (_student!.avatarUrl!),
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, __, ___) =>
                                    Container(color: Colors.grey.shade300),
                          )
                          : Container(color: Colors.grey.shade300),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: _StudentInfoCard(
                    student: _student,
                    classInfo: _classInfo,
                    isLoading: _isLoading,
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _SliverTabBarDelegate(
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    labelColor: AppColors.primary,
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: AppColors.primary,
                    tabs: const [
                      Tab(text: 'Tổng quan'),
                      Tab(text: 'Học vụ'),
                      Tab(text: 'Chuyên cần'),
                      Tab(text: 'Điểm'),
                      Tab(text: 'Ghi chú'),
                    ],
                  ),
                ),
              ),
            ],
        body: TabBarView(
          controller: _tabController,
          children: [
            // Tab 1: Tổng quan
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OverviewSection(
                    student: _student,
                    latestReport:
                        _semesterReports.isNotEmpty
                            ? _semesterReports.last
                            : null,
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Học tập - HK hiện tại',
                    child: _CurrentSemesterDetail(
                      latestReport:
                          _semesterReports.isNotEmpty
                              ? _semesterReports.last
                              : null,
                      allReports: _semesterReports,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Hoạt động đã đăng ký',
                    child: _RegisteredActivitiesSection(
                      studentId: widget.studentId,
                      semesters: _semesterReports,
                      selectedSemesterId: _selectedSemesterId,
                      onSemesterChanged: (id) async {
                        setState(() {
                          _selectedSemesterId = id;
                        });
                        if (id != null) {
                          try {
                            final prov = Provider.of<PointsProvider>(
                              context,
                              listen: false,
                            );
                            await prov.fetchStudentPoints(
                              studentId: widget.studentId,
                              semesterId: id,
                            );
                            await prov.fetchStudentSocialTotal(
                              studentId: widget.studentId,
                            );
                          } catch (e) {
                            developer.log(
                              'Failed to load points on semester change: $e',
                              name: 'StudentDetail',
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Tab 2: Học vụ
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _SectionCard(
                    title: 'Báo cáo học kỳ',
                    child: _SemesterReportsList(reports: _semesterReports),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Thông báo học vụ',
                    child: _AcademicWarningsList(warnings: _academicWarnings),
                  ),
                ],
              ),
            ),

            // Tab 3: Chuyên cần
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _SectionCard(
                    title: 'Thống kê chuyên cần',
                    child: _AttendanceStatsCard(
                      semesterReports: _semesterReports,
                    ),
                  ),
                ],
              ),
            ),

            // Tab 4: Điểm
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _SectionCard(
                    title: 'Điểm các môn học',
                    child: _CourseGradesList(grades: _courseGrades),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),

            // Tab 5: Ghi chú
            _buildNotesAndFeedbacksTab(),
          ],
        ),
      ),
      floatingActionButton: _buildFabForTab(_tabController.index),
    );
  }

  Widget _buildNotesAndFeedbacksTab() {
    return Consumer2<MonitoringNotesProvider, PointFeedbackProvider>(
      builder: (context, notesProv, feedbackProv, _) {
        if (notesProv.isLoading || feedbackProv.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            body: Column(
              children: [
                const TabBar(
                  labelColor: AppColors.primary,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: AppColors.primary,
                  tabs: [
                    Tab(icon: Icon(Icons.note), text: 'Ghi chú'),
                    Tab(icon: Icon(Icons.feedback), text: 'Phản hồi'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Tab Ghi chú
                      _buildMonitoringNotesSection(notesProv),
                      // Tab Phản hồi
                      _buildPointFeedbacksSection(feedbackProv),
                    ],
                  ),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: _showCreateNoteDialog,
              label: const Text('Thêm ghi chú mới'),
              icon: const Icon(Icons.note_add),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMonitoringNotesSection(MonitoringNotesProvider notesProv) {
    if (notesProv.notes.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.note_add, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'Chưa có ghi chú theo dõi',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: notesProv.notes.length,
      itemBuilder: (context, index) {
        final note = notesProv.notes[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            leading: Icon(
              _getCategoryIcon(note['category']),
              color: _getCategoryColor(note['category']),
            ),
            title: Text(note['title'] ?? ''),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_getCategoryLabel(note['category'])} • ${_formatDate(note['created_at'])}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                if (note['advisor'] != null)
                  Text(
                    'Bởi: ${note['advisor']['full_name']}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(note['content'] ?? ''),
                    if (note['semester'] != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${note['semester']['semester_name']} - ${note['semester']['academic_year']}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPointFeedbacksSection(PointFeedbackProvider feedbackProv) {
    if (feedbackProv.feedbacks.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.feedback_outlined, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('Chưa có phản hồi nào', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: feedbackProv.feedbacks.length,
      itemBuilder: (context, index) {
        final feedback = feedbackProv.feedbacks[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            leading: Icon(
              _getFeedbackStatusIcon(feedback['status']),
              color: _getFeedbackStatusColor(feedback['status']),
            ),
            title: Text(
              feedback['feedback_content']?.length > 50
                  ? '${feedback['feedback_content'].substring(0, 50)}...'
                  : feedback['feedback_content'] ?? '',
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getFeedbackStatusColor(
                          feedback['status'],
                        ).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _getFeedbackStatusLabel(feedback['status']),
                        style: TextStyle(
                          fontSize: 11,
                          color: _getFeedbackStatusColor(feedback['status']),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatDate(feedback['created_at']),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
                if (feedback['semester'] != null)
                  Text(
                    feedback['semester']['semester_name'] ?? '',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nội dung phản hồi:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(feedback['feedback_content'] ?? ''),
                    if (feedback['advisor_response'] != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.blue.withOpacity(0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Phản hồi của cố vấn:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(feedback['advisor_response']),
                            if (feedback['advisor'] != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Bởi: ${feedback['advisor']['full_name']} • ${_formatDate(feedback['response_at'])}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (feedback['status'] == 'pending') ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _handleApproveFeedback(feedback),
                              icon: const Icon(
                                Icons.check,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Phê duyệt',
                                style: TextStyle(color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _handleRejectFeedback(feedback),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Từ chối',
                                style: TextStyle(color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleApproveFeedback(Map<String, dynamic> feedback) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Phê duyệt phản hồi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nội dung phản hồi:'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    feedback['feedback_content']?.length > 100
                        ? '${feedback['feedback_content'].substring(0, 100)}...'
                        : feedback['feedback_content'] ?? '',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Phản hồi của bạn:'),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Nhập phản hồi của bạn...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text(
                  'Phê duyệt',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      final feedbackProv = Provider.of<PointFeedbackProvider>(
        context,
        listen: false,
      );
      final success = await feedbackProv.respondToFeedback(
        feedbackId: feedback['feedback_id'],
        status: 'approved',
        advisorResponse: controller.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success ? 'Đã phê duyệt phản hồi thành công' : 'Có lỗi xảy ra',
            ),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleRejectFeedback(Map<String, dynamic> feedback) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Từ chối phản hồi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nội dung phản hồi:'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    feedback['feedback_content']?.length > 100
                        ? '${feedback['feedback_content'].substring(0, 100)}...'
                        : feedback['feedback_content'] ?? '',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Lý do từ chối:'),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Nhập lý do từ chối...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Từ chối',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      final feedbackProv = Provider.of<PointFeedbackProvider>(
        context,
        listen: false,
      );
      final success = await feedbackProv.respondToFeedback(
        feedbackId: feedback['feedback_id'],
        status: 'rejected',
        advisorResponse: controller.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? 'Đã từ chối phản hồi' : 'Có lỗi xảy ra'),
            backgroundColor: success ? Colors.orange : Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showCreateNoteDialog() async {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    String selectedCategory = 'academic';
    final categories = [
      {'value': 'academic', 'label': 'Học tập'},
      {'value': 'personal', 'label': 'Cá nhân'},
      {'value': 'attendance', 'label': 'Chuyên cần'},
      {'value': 'other', 'label': 'Khác'},
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setState) => AlertDialog(
                  title: const Text('Thêm ghi chú theo dõi'),
                  content: SizedBox(
                    width: double.maxFinite,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Danh mục:'),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: selectedCategory,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          items:
                              categories
                                  .map(
                                    (cat) => DropdownMenuItem(
                                      value: cat['value'],
                                      child: Text(cat['label']!),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedCategory = value ?? 'academic';
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        const Text('Tiêu đề:'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: titleController,
                          decoration: const InputDecoration(
                            hintText: 'Nhập tiêu đề ghi chú...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text('Nội dung:'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: contentController,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Nhập nội dung ghi chú...',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Hủy'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Thêm ghi chú'),
                    ),
                  ],
                ),
          ),
    );

    if (confirmed == true &&
        titleController.text.trim().isNotEmpty &&
        contentController.text.trim().isNotEmpty) {
      final notesProv = Provider.of<MonitoringNotesProvider>(
        context,
        listen: false,
      );

      // Get current semester - for now use a default value, you can enhance this
      const int defaultSemesterId = 1;

      final success = await notesProv.createNote(
        userCode: _student?.userCode ?? '',
        semesterId: defaultSemesterId,
        category: selectedCategory,
        title: titleController.text.trim(),
        content: contentController.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success ? 'Đã thêm ghi chú thành công' : 'Có lỗi xảy ra',
            ),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  IconData _getCategoryIcon(String? category) {
    switch (category) {
      case 'academic':
        return Icons.school;
      case 'personal':
        return Icons.person;
      case 'attendance':
        return Icons.access_time;
      case 'other':
      default:
        return Icons.note;
    }
  }

  Color _getCategoryColor(String? category) {
    switch (category) {
      case 'academic':
        return Colors.blue;
      case 'personal':
        return Colors.green;
      case 'attendance':
        return Colors.orange;
      case 'other':
      default:
        return Colors.grey;
    }
  }

  String _getCategoryLabel(String? category) {
    switch (category) {
      case 'academic':
        return 'Học tập';
      case 'personal':
        return 'Cá nhân';
      case 'attendance':
        return 'Chuyên cần';
      case 'other':
        return 'Khác';
      default:
        return category ?? '';
    }
  }

  IconData _getFeedbackStatusIcon(String? status) {
    switch (status) {
      case 'pending':
        return Icons.hourglass_empty;
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      default:
        return Icons.feedback;
    }
  }

  Color _getFeedbackStatusColor(String? status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _getFeedbackStatusLabel(String? status) {
    switch (status) {
      case 'pending':
        return 'Chờ xử lý';
      case 'approved':
        return 'Đã phê duyệt';
      case 'rejected':
        return 'Đã từ chối';
      default:
        return status ?? '';
    }
  }

  Widget? _buildFabForTab(int index) {
    switch (index) {
      case 1:
        return FloatingActionButton.extended(
          onPressed: () {},
          label: const Text('Tạo cảnh báo'),
          icon: const Icon(Icons.add_alert),
        );
      default:
        return null;
    }
  }
}

// ---------- Helper Widgets ----------

String _formatDate(dynamic d) {
  if (d == null) return '';
  if (d is DateTime) return '${d.day}/${d.month}/${d.year}';
  try {
    final dt = DateTime.parse(d.toString());
    return '${dt.day}/${dt.month}/${dt.year}';
  } catch (_) {
    return d.toString();
  }
}

class _StudentInfoCard extends StatelessWidget {
  final Student? student;
  final Map<String, dynamic>? classInfo;
  final bool isLoading;

  const _StudentInfoCard({
    Key? key,
    required this.student,
    required this.classInfo,
    this.isLoading = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SizedBox(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final className = classInfo?['class_name'] ?? '-';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundImage:
                  student?.avatarUrl != null
                      ? NetworkImage(
                        ApiService.baseUrl.replaceAll('/api', '') +
                            student!.avatarUrl!,
                      )
                      : null,
              child:
                  student?.avatarUrl == null ? const Icon(Icons.person) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student?.fullName ?? '-',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('MSSV: ${student?.userCode ?? '-'}'),
                  const SizedBox(height: 6),
                  Text('$className • ${student?.email ?? '-'}'),
                  Text('SĐT: ${student?.phoneNumber ?? '-'}'),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Chip(
              label: Text(
                _statusLabel(student?.status),
                style: TextStyle(color: _statusColor(context, student?.status)),
              ),
              backgroundColor: _statusColor(
                context,
                student?.status,
              ).withOpacity(0.14),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String? status) {
    final s = status?.toLowerCase() ?? '';
    switch (s) {
      case 'studying':
        return 'Đang học';
      case 'reserved':
      case 'paused':
        return 'Bảo lưu';
      case 'quit':
      case 'withdrawn':
        return 'Ngừng học';
      default:
        return s.isEmpty ? '—' : s[0].toUpperCase() + s.substring(1);
    }
  }

  Color _statusColor(BuildContext context, String? status) {
    final s = status?.toLowerCase() ?? '';
    switch (s) {
      case 'studying':
        return Colors.green.shade700;
      case 'reserved':
      case 'paused':
        return Colors.orange.shade700;
      case 'quit':
      case 'withdrawn':
        return Colors.red.shade700;
      default:
        return Theme.of(context).colorScheme.onSurface.withOpacity(0.8);
    }
  }
}

class _OverviewSection extends StatelessWidget {
  final Student? student;
  final SemesterReport? latestReport;

  const _OverviewSection({Key? key, this.student, this.latestReport})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    final cpa10 = latestReport?.cpa10Scale ?? 0.0;
    final cpa4 = latestReport?.cpa4Scale ?? 0.0;
    final totalCredits = latestReport?.creditsPassed ?? 0;

    String classification = _getClassification(cpa10);
    Color classColor = _getClassificationColor(cpa10);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thông tin liên hệ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _InfoItem('Email', student?.email ?? '-'),
            const SizedBox(height: 8),
            _InfoItem('Số điện thoại', student?.phoneNumber ?? '-'),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GPA: ${cpa10.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tín chỉ: $totalCredits/${latestReport?.creditsRegistered ?? 0}',
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: classColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: classColor),
                  ),
                  child: Text(
                    'Xếp loại: $classification',
                    style: TextStyle(
                      color: classColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: cpa10 / 10.0,
              backgroundColor: Colors.grey.shade300,
              valueColor: AlwaysStoppedAnimation<Color>(classColor),
            ),
          ],
        ),
      ),
    );
  }

  String _getClassification(double gpa) {
    if (gpa >= 9.0) return 'Xuất sắc';
    if (gpa >= 8.0) return 'Giỏi';
    if (gpa >= 7.0) return 'Khá';
    if (gpa >= 5.0) return 'Trung bình';
    return 'Yếu';
  }

  Color _getClassificationColor(double gpa) {
    if (gpa >= 9.0) return Colors.purple;
    if (gpa >= 8.0) return Colors.green;
    if (gpa >= 7.0) return Colors.blue;
    if (gpa >= 5.0) return Colors.orange;
    return Colors.red;
  }
}

class _InfoItem extends StatelessWidget {
  final String label;
  final String value;

  const _InfoItem(this.label, this.value, {Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({Key? key, required this.title, required this.child})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _SemesterReportsList extends StatelessWidget {
  final List<SemesterReport> reports;

  const _SemesterReportsList({Key? key, required this.reports})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return const Text('Chưa có báo cáo học kỳ');
    }

    return Column(
      children:
          reports.map((report) {
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Học kỳ ${report.semesterId}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GPA: ${report.gpa?.toStringAsFixed(2) ?? '-'}',
                              ),
                              Text(
                                'CPA (10): ${report.cpa10Scale?.toStringAsFixed(2) ?? '-'}',
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('TC đăng ký: ${report.creditsRegistered}'),
                              Text('TC đạt: ${report.creditsPassed}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Điểm RL: ${report.trainingPointSummary}',
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Điểm CTXH: ${report.socialPointSummary}',
                          ),
                        ),
                      ],
                    ),
                    if (report.outcome != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Kết quả: ${report.outcome}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
    );
  }
}

class _CurrentSemesterDetail extends StatelessWidget {
  final SemesterReport? latestReport;
  final List<SemesterReport> allReports;

  const _CurrentSemesterDetail({
    Key? key,
    this.latestReport,
    this.allReports = const [],
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (latestReport == null) {
      return const Text('Không có dữ liệu học kỳ hiện tại');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'GPA học kỳ: ${latestReport!.gpa?.toStringAsFixed(2) ?? '-'}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          'CPA tích lũy (10): ${latestReport!.cpa10Scale?.toStringAsFixed(2) ?? '-'}',
        ),
        Text(
          'Tín chỉ đăng ký: ${latestReport!.creditsRegistered} • Tín chỉ đạt: ${latestReport!.creditsPassed}',
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _RegisteredActivitiesSection extends StatelessWidget {
  final int studentId;
  final List<SemesterReport> semesters;
  final int? selectedSemesterId;
  final ValueChanged<int?> onSemesterChanged;

  const _RegisteredActivitiesSection({
    Key? key,
    required this.studentId,
    required this.semesters,
    required this.selectedSemesterId,
    required this.onSemesterChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final semProv = Provider.of<SemesterProvider>(context, listen: false);
    if (semProv.semesters.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        semProv.fetchSemesters();
      });
    }
    final semItems =
        semesters.map((s) {
          final meta = semProv.getSemesterById(s.semesterId);
          final label =
              meta != null
                  ? '${meta.semesterName} ${meta.academicYear}'
                  : 'Học kỳ ${s.semesterId}';
          return DropdownMenuItem<int>(value: s.semesterId, child: Text(label));
        }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'Chọn học kỳ:',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButton<int?>(
                value: selectedSemesterId,
                items: semItems,
                hint: const Text('Chọn học kỳ'),
                isExpanded: true,
                onChanged: onSemesterChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Consumer<PointsProvider>(
          builder: (context, prov, _) {
            if (prov.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final summary = prov.summary;
            final socialSummary = prov.socialSummary;
            final training = summary?.trainingActivities ?? [];
            final social =
                socialSummary?.socialActivities ??
                summary?.socialActivities ??
                [];

            final totalTraining = summary?.totalTrainingPoints ?? 0.0;
            final totalSocial =
                socialSummary?.totalSocialPoints ??
                summary?.totalSocialPoints ??
                0.0;

            if ((training.isEmpty) && (social.isEmpty)) {
              return const Center(
                child: Text('Không có hoạt động trong kỳ này'),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tổng điểm rèn luyện: ${totalTraining.toStringAsFixed(1)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Tổng điểm CTXH: ${totalSocial.toStringAsFixed(1)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (training.isNotEmpty) ...[
                  const Text(
                    'Hoạt động cộng điểm rèn luyện',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...training.map(
                    (a) => Card(
                      child: ListTile(
                        title: Text(a.activityTitle),
                        subtitle: Text(
                          '${a.roleName} • ${a.activityDate != null ? _formatDate(a.activityDate) : ''}',
                        ),
                        trailing: Text(
                          '+${a.pointsAwarded.toStringAsFixed(0)}',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (social.isNotEmpty) ...[
                  const Text(
                    'Hoạt động CTXH',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  ...social.map(
                    (a) => Card(
                      child: ListTile(
                        title: Text(a.activityTitle),
                        subtitle: Text(
                          '${a.roleName} • ${a.activityDate != null ? _formatDate(a.activityDate) : ''}',
                        ),
                        trailing: Text(
                          '+${a.pointsAwarded.toStringAsFixed(0)}',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AcademicWarningsList extends StatelessWidget {
  final List<Map<String, dynamic>> warnings;

  const _AcademicWarningsList({Key? key, required this.warnings})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (warnings.isEmpty) {
      return const Text('Không có cảnh báo học vụ');
    }

    return Column(
      children:
          warnings.map((w) {
            return ListTile(
              title: Text(w['title'] ?? ''),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nội dung: ${w['content'] ?? ''}'),
                  if (w['advice'] != null) Text('Lời khuyên: ${w['advice']}'),
                  Text('Ngày tạo: ${_formatDate(w['created_at'])}'),
                ],
              ),
            );
          }).toList(),
    );
  }
}

class _AttendanceStatsCard extends StatelessWidget {
  final List<SemesterReport> semesterReports;

  const _AttendanceStatsCard({Key? key, required this.semesterReports})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (semesterReports.isEmpty) {
      return const Text('Chưa có dữ liệu chuyên cần');
    }

    final latestReport = semesterReports.last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Điểm rèn luyện: ${latestReport.trainingPointSummary}'),
        const SizedBox(height: 8),
        Text('Điểm công tác xã hội: ${latestReport.socialPointSummary}'),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: latestReport.trainingPointSummary / 100,
          backgroundColor: Colors.grey.shade300,
          valueColor: AlwaysStoppedAnimation<Color>(
            latestReport.trainingPointSummary >= 70
                ? Colors.green
                : Colors.orange,
          ),
        ),
      ],
    );
  }
}

class _CourseGradesList extends StatelessWidget {
  final List<Map<String, dynamic>> grades;

  const _CourseGradesList({Key? key, required this.grades}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (grades.isEmpty) {
      return const Text('Chưa có điểm');
    }

    return Column(
      children:
          grades.map((grade) {
            final course = grade['course'] as Map<String, dynamic>?;
            final semester = grade['semester'] as Map<String, dynamic>?;

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                title: Text(course?['course_name'] ?? '-'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mã môn: ${course?['course_code'] ?? '-'}'),
                    Text(
                      'Học kỳ: ${semester?['semester_name'] ?? '-'} ${semester?['academic_year'] ?? ''}',
                    ),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${grade['grade_value'] ?? '-'}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${grade['grade_letter'] ?? '-'}',
                      style: TextStyle(
                        color: _getGradeColor(grade['status']?.toString()),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
    );
  }

  Color _getGradeColor(String? status) {
    if (status == 'passed') return Colors.green;
    if (status == 'failed') return Colors.red;
    return Colors.grey;
  }
}

class _PointsSummary extends StatelessWidget {
  final List<SemesterReport> semesterReports;

  const _PointsSummary({Key? key, required this.semesterReports})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (semesterReports.isEmpty) {
      return const Text('Chưa có dữ liệu điểm');
    }

    final totalTraining = semesterReports.fold<int>(
      0,
      (sum, r) => sum + r.trainingPointSummary,
    );

    final totalSocial = semesterReports.fold<int>(
      0,
      (sum, r) => sum + r.socialPointSummary,
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start);
  }
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar _tabBar;

  _SliverTabBarDelegate(this._tabBar);

  @override
  double get minExtent => _tabBar.preferredSize.height;

  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _SliverTabBarDelegate oldDelegate) => false;
}
