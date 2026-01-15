import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:developer' as developer;

import '../../../providers/points_provider.dart';
import '../../../providers/semester_provider.dart';
import '../../../services/api_service.dart';
import '../../../constants/app_colors.dart';

class PointsManagementScreen extends StatefulWidget {
  const PointsManagementScreen({Key? key}) : super(key: key);

  @override
  State<PointsManagementScreen> createState() => _PointsManagementScreenState();
}

class _PointsManagementScreenState extends State<PointsManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _isLoading = true;
  String? _errorMessage;
  int? _selectedSemesterId;

  // Complaint form state
  final TextEditingController _complaintCtrl = TextEditingController();
  File? _evidenceImage;
  bool _submitting = false;

  // Point feedbacks state
  List<Map<String, dynamic>> _pointFeedbacks = [];
  bool _feedbacksLoading = false;
  String? _feedbacksError;

  // Monitoring notes state
  List<Map<String, dynamic>> _monitoringNotes = [];
  bool _notesLoading = false;
  String? _notesError;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final semProv = Provider.of<SemesterProvider>(context, listen: false);
      final pointsProv = Provider.of<PointsProvider>(context, listen: false);

      // Fetch semesters first
      await semProv.fetchSemesters();

      // Select latest semester as default
      if (semProv.semesters.isNotEmpty) {
        _selectedSemesterId = semProv.semesters
            .map((s) => s.semesterId)
            .reduce((a, b) => a > b ? a : b);

        // Fetch points for selected semester
        if (_selectedSemesterId != null) {
          await pointsProv.fetchPoints(semesterId: _selectedSemesterId);
          await pointsProv.fetchStudentSocialTotal();
        }
      }

      // Load point feedbacks
      await _loadPointFeedbacks();
      
      // Load monitoring notes
      await _loadMonitoringNotes();
    } catch (e, s) {
      developer.log(
        'PointsManagement: error loading data',
        error: e,
        stackTrace: s,
        name: 'PointsManagement',
      );
      _errorMessage = 'Không thể tải dữ liệu: $e';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMonitoringNotes() async {
    setState(() {
      _notesLoading = true;
      _notesError = null;
    });

    try {
      final api = ApiService.instance;
      final resp = await api.getMonitoringNotes(
        semesterId: _selectedSemesterId,
      );

      final data = resp['data'] ?? resp;
      if (data is List) {
        _monitoringNotes = List<Map<String, dynamic>>.from(data);
      } else {
        _monitoringNotes = [];
      }
    } catch (e) {
      developer.log(
        'Failed to load monitoring notes: $e',
        name: 'PointsManagement',
      );
      _notesError = 'Không thể tải ghi chú: $e';
      _monitoringNotes = [];
    } finally {
      if (mounted) setState(() => _notesLoading = false);
    }
  }

  Future<void> _loadPointFeedbacks() async {
    setState(() {
      _feedbacksLoading = true;
      _feedbacksError = null;
    });

    try {
      final pointsProv = Provider.of<PointsProvider>(context, listen: false);
      final resp = await pointsProv.getPointFeedbacks(
        semesterId: _selectedSemesterId,
      );

      final data = resp['data'] ?? resp;
      if (data is List) {
        _pointFeedbacks = List<Map<String, dynamic>>.from(data);
      } else {
        _pointFeedbacks = [];
      }
    } catch (e) {
      developer.log(
        'Failed to load point feedbacks: $e',
        name: 'PointsManagement',
      );
      _feedbacksError = 'Không thể tải phản hồi: $e';
      _pointFeedbacks = [];
    } finally {
      if (mounted) setState(() => _feedbacksLoading = false);
    }
  }

  Future<void> _onSemesterChanged(int? semesterId) async {
    if (semesterId == null) return;

    setState(() {
      _selectedSemesterId = semesterId;
      _isLoading = true;
    });

    try {
      final pointsProv = Provider.of<PointsProvider>(context, listen: false);
      await pointsProv.fetchPoints(semesterId: semesterId);
      await pointsProv.fetchStudentSocialTotal();
      await _loadPointFeedbacks();
      await _loadMonitoringNotes();
    } catch (e) {
      developer.log(
        'Failed to load points on semester change: $e',
        name: 'PointsManagement',
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không thể tải dữ liệu: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _complaintCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    if (res != null && res.files.isNotEmpty) {
      final path = res.files.single.path;
      if (path != null) {
        setState(() => _evidenceImage = File(path));
      }
    }
  }

  Future<void> _openComplaintSheet() async {
    _complaintCtrl.clear();
    _evidenceImage = null;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Wrap(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Phản hồi điểm',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _complaintCtrl,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Mô tả phản hồi...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.photo),
                          label: const Text('Thêm minh chứng'),
                        ),
                        const SizedBox(width: 12),
                        if (_evidenceImage != null)
                          const Expanded(
                            child: Text(
                              '1 tệp đã chọn',
                              style: TextStyle(fontStyle: FontStyle.italic),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed:
                            _submitting
                                ? null
                                : () async {
                                  final content = _complaintCtrl.text.trim();
                                  if (content.isEmpty) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      const SnackBar(
                                        content: Text('Vui lòng nhập nội dung'),
                                      ),
                                    );
                                    return;
                                  }
                                  if (_selectedSemesterId == null) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      const SnackBar(
                                        content: Text('Vui lòng chọn học kỳ'),
                                      ),
                                    );
                                    return;
                                  }
                                  setState(() => _submitting = true);
                                  try {
                                    final pointsProvider =
                                        Provider.of<PointsProvider>(
                                          context,
                                          listen: false,
                                        );
                                    final success = await pointsProvider
                                        .submitPointFeedback(
                                          semesterId: _selectedSemesterId!,
                                          content: content,
                                          attachmentPath: _evidenceImage?.path,
                                        );

                                    if (!mounted) return;

                                    if (success) {
                                      Navigator.of(context).pop();
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Gửi phản hồi thành công',
                                          ),
                                          backgroundColor: Colors.green,
                                        ),
                                      ); // Reload feedbacks list
                                      await _loadPointFeedbacks();
                                    } else {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Lỗi: ${pointsProvider.error ?? "Không thể gửi phản hồi"}',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Lỗi: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  } finally {
                                    if (mounted)
                                      setState(() => _submitting = false);
                                  }
                                },
                        child:
                            _submitting
                                ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                                : const Text('Gửi phản hồi'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _getClassification(double points) {
    if (points >= 90) return 'Xuất sắc';
    if (points >= 80) return 'Tốt';
    if (points >= 65) return 'Khá';
    if (points >= 50) return 'Trung bình';
    if (points >= 35) return 'Yếu';
    return 'Kém';
  }

  Color _getClassificationColor(double points) {
    if (points >= 90) return Colors.purple;
    if (points >= 80) return Colors.green;
    if (points >= 65) return Colors.blue;
    if (points >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý điểm'),
          backgroundColor: AppColors.primary,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Quản lý điểm'),
          backgroundColor: AppColors.primary,
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!),
              TextButton(
                onPressed: _loadInitialData,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quản lý điểm'),
        backgroundColor: AppColors.primary,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Tổng quan'),
            Tab(text: 'Hoạt động'),
            Tab(text: 'Phản hồi'),
            Tab(text: 'Ghi chú'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Semester selector
          _SemesterSelector(
            selectedSemesterId: _selectedSemesterId,
            onChanged: _onSemesterChanged,
          ),
          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Tổng quan
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _OverviewCard(
                        classification: _getClassification,
                        classificationColor: _getClassificationColor,
                      ),
                      const SizedBox(height: 16),
                      _DetailScoresCard(),
                    ],
                  ),
                ),
                // Tab 2: Hoạt động
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _ActivitiesList(formatDate: _formatDate),
                ),
                // Tab 3: Phản hồi
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _PointFeedbacksList(formatDate: _formatDate),
                ),
                // Tab 4: Ghi chú
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _MonitoringNotesList(formatDate: _formatDate),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openComplaintSheet,
        backgroundColor: AppColors.danger,
        icon: const Icon(Icons.flag),
        label: const Text('Phản hồi điểm'),
      ),
    );
  }
}

// ---------- Helper Widgets ----------

class _PointFeedbacksList extends StatelessWidget {
  final String Function(DateTime) formatDate;

  const _PointFeedbacksList({Key? key, required this.formatDate})
    : super(key: key);

  @override
  Widget build(BuildContext context) {
    final state =
        context.findAncestorStateOfType<_PointsManagementScreenState>();

    if (state?._feedbacksLoading == true) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state?._feedbacksError != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(state!._feedbacksError!),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => state._loadPointFeedbacks(),
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final feedbacks = state?._pointFeedbacks ?? [];

    if (feedbacks.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inbox_outlined, size: 48, color: Colors.grey),
                SizedBox(height: 16),
                Text('Chưa có phản hồi nào'),
                SizedBox(height: 8),
                Text(
                  'Sử dụng nút "Phản hồi điểm" để gửi phản hồi mới',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children:
          feedbacks.map<Widget>((feedback) {
            final status = feedback['status']?.toString() ?? 'pending';
            final createdAt = feedback['created_at']?.toString();
            final responseAt = feedback['response_at']?.toString();

            DateTime? createdDate;
            DateTime? responseDate;

            try {
              if (createdAt != null) createdDate = DateTime.parse(createdAt);
              if (responseAt != null) responseDate = DateTime.parse(responseAt);
            } catch (e) {
              // Ignore parse errors
            }

            return Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExpansionTile(
                leading: _getStatusIcon(status),
                title: Text(
                  'Phản hồi điểm #${feedback['feedback_id']?.toString() ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _getStatusChip(status),
                    if (createdDate != null)
                      Text('Ngày gửi: ${formatDate(createdDate)}'),
                    if (responseDate != null && status != 'pending')
                      Text('Ngày phản hồi: ${formatDate(responseDate)}'),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (feedback['feedback_content'] != null) ...[
                          const Text(
                            'Nội dung phản hồi:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              feedback['feedback_content'].toString(),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        if (feedback['attachment_path'] != null) ...[
                          Row(
                            children: [
                              const Icon(Icons.attach_file, size: 16),
                              const SizedBox(width: 4),
                              const Text('Có file đính kèm'),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],

                        if (status != 'pending' &&
                            feedback['advisor_response'] != null) ...[
                          const Text(
                            'Phản hồi từ cố vấn:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color:
                                  status == 'approved'
                                      ? Colors.green.shade50
                                      : Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    status == 'approved'
                                        ? Colors.green.shade200
                                        : Colors.red.shade200,
                              ),
                            ),
                            child: Text(
                              feedback['advisor_response'].toString(),
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (feedback['advisor'] != null) ...[
                            Row(
                              children: [
                                const Icon(Icons.person, size: 16),
                                const SizedBox(width: 4),
                                Text(
                                  'Phản hồi bởi: ${feedback['advisor']['full_name']?.toString() ?? 'Cố vấn'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],

                        if (status == 'pending') ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.shade200),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.pending,
                                  size: 16,
                                  color: Colors.orange,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Đang chờ cố vấn phản hồi...',
                                  style: TextStyle(color: Colors.orange),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
    );
  }

  Widget _getStatusIcon(String status) {
    switch (status) {
      case 'approved':
        return const CircleAvatar(
          backgroundColor: Colors.green,
          radius: 16,
          child: Icon(Icons.check, color: Colors.white, size: 16),
        );
      case 'rejected':
        return const CircleAvatar(
          backgroundColor: Colors.red,
          radius: 16,
          child: Icon(Icons.close, color: Colors.white, size: 16),
        );
      default:
        return const CircleAvatar(
          backgroundColor: Colors.orange,
          radius: 16,
          child: Icon(Icons.pending, color: Colors.white, size: 16),
        );
    }
  }

  Widget _getStatusChip(String status) {
    Color color;
    String label;

    switch (status) {
      case 'approved':
        color = Colors.green;
        label = 'Đã duyệt';
        break;
      case 'rejected':
        color = Colors.red;
        label = 'Từ chối';
        break;
      default:
        color = Colors.orange;
        label = 'Chờ duyệt';
    }

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _MonitoringNotesList extends StatelessWidget {
  final String Function(DateTime) formatDate;

  const _MonitoringNotesList({Key? key, required this.formatDate})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final state =
        context.findAncestorStateOfType<_PointsManagementScreenState>();

    if (state?._notesLoading == true) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state?._notesError != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(state!._notesError!),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => state._loadMonitoringNotes(),
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final notes = state?._monitoringNotes ?? [];

    if (notes.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.note_outlined, size: 48, color: Colors.grey),
                SizedBox(height: 16),
                Text('Chưa có ghi chú theo dõi nào'),
                SizedBox(height: 8),
                Text(
                  'Cố vấn sẽ thêm ghi chú theo dõi khi cần thiết',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: notes.map<Widget>((note) {
        final createdAt = note['created_at']?.toString();
        final category = note['category']?.toString() ?? '';

        DateTime? createdDate;
        try {
          if (createdAt != null) createdDate = DateTime.parse(createdAt);
        } catch (e) {
          // Ignore parse errors
        }

        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ExpansionTile(
            leading: _getCategoryIcon(category),
            title: Text(
              note['title']?.toString() ?? 'Ghi chú',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _getCategoryChip(category),
                if (createdDate != null)
                  Text('Ngày tạo: ${formatDate(createdDate)}'),
                if (note['advisor'] != null)
                  Text(
                    'Bởi: ${note['advisor']['full_name']?.toString() ?? 'Cố vấn'}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (note['content'] != null) ...[
                      const Text(
                        'Nội dung:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Text(note['content'].toString()),
                      ),
                      const SizedBox(height: 12),
                    ],
                    
                    // Academic data from API
                    if (note['student_academic_data'] != null) ...[
                      const Text(
                        'Thông tin học vụ:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (note['student_academic_data']['gpa_semester'] != null)
                              Text('GPA học kỳ: ${note['student_academic_data']['gpa_semester']}'),
                            if (note['student_academic_data']['cpa_semester'] != null)
                              Text('CPA tích lũy: ${note['student_academic_data']['cpa_semester']}'),
                            if (note['student_academic_data']['training_points_semester'] != null)
                              Text('Điểm rèn luyện: ${note['student_academic_data']['training_points_semester']}'),
                            if (note['student_academic_data']['social_points_cumulative'] != null)
                              Text('Điểm CTXH tích lũy: ${note['student_academic_data']['social_points_cumulative']}'),
                            if (note['student_academic_data']['academic_warnings_count'] != null)
                              Text('Số cảnh báo học vụ: ${note['student_academic_data']['academic_warnings_count']}'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    
                    if (note['semester'] != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Học kỳ: ${note['semester']['semester_name']?.toString() ?? ''} ${note['semester']['academic_year']?.toString() ?? ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _getCategoryIcon(String category) {
    switch (category) {
      case 'academic':
        return const CircleAvatar(
          backgroundColor: Colors.blue,
          radius: 16,
          child: Icon(Icons.school, color: Colors.white, size: 16),
        );
      case 'personal':
        return const CircleAvatar(
          backgroundColor: Colors.green,
          radius: 16,
          child: Icon(Icons.person, color: Colors.white, size: 16),
        );
      case 'attendance':
        return const CircleAvatar(
          backgroundColor: Colors.orange,
          radius: 16,
          child: Icon(Icons.access_time, color: Colors.white, size: 16),
        );
      case 'other':
      default:
        return const CircleAvatar(
          backgroundColor: Colors.grey,
          radius: 16,
          child: Icon(Icons.note, color: Colors.white, size: 16),
        );
    }
  }

  Widget _getCategoryChip(String category) {
    Color color;
    String label;

    switch (category) {
      case 'academic':
        color = Colors.blue;
        label = 'Học tập';
        break;
      case 'personal':
        color = Colors.green;
        label = 'Cá nhân';
        break;
      case 'attendance':
        color = Colors.orange;
        label = 'Chuyên cần';
        break;
      case 'other':
        color = Colors.grey;
        label = 'Khác';
        break;
      default:
        color = Colors.grey;
        label = category.isNotEmpty ? category : 'Chung';
    }

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _SemesterSelector extends StatelessWidget {
  final int? selectedSemesterId;
  final ValueChanged<int?> onChanged;

  const _SemesterSelector({
    Key? key,
    required this.selectedSemesterId,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final semProv = Provider.of<SemesterProvider>(context);

    if (semProv.semesters.isEmpty) {
      return const SizedBox.shrink();
    }

    final semItems =
        semProv.semesters.map((s) {
          final label = '${s.semesterName} ${s.academicYear}';
          return DropdownMenuItem<int>(value: s.semesterId, child: Text(label));
        }).toList();

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
        child: Row(
          children: [
            const Icon(Icons.calendar_month, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButton<int?>(
                value: selectedSemesterId,
                isExpanded: true,
                items: semItems,
                hint: const Text('Chọn học kỳ'),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final String Function(double) classification;
  final Color Function(double) classificationColor;

  const _OverviewCard({
    Key? key,
    required this.classification,
    required this.classificationColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<PointsProvider>(
      builder: (context, prov, _) {
        if (prov.isLoading) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final trainingPoints = prov.summary?.totalTrainingPoints ?? 0.0;
        final socialPoints =
            prov.socialSummary?.totalSocialPoints ??
            prov.summary?.totalSocialPoints ??
            0.0;
        final percent = (trainingPoints / 100).clamp(0.0, 1.0);
        final classText = classification(trainingPoints);
        final classColor = classificationColor(trainingPoints);

        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tổng hợp điểm',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    // Animated circular indicator
                    SizedBox(
                      width: 110,
                      height: 110,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: percent),
                        duration: const Duration(milliseconds: 800),
                        builder:
                            (ctx, value, child) => Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: value,
                                  strokeWidth: 10,
                                  backgroundColor: Colors.grey.shade200,
                                  color: classColor,
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${(value * 100).toStringAsFixed(0)}/100',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const Text(
                                      'Rèn luyện',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Điểm rèn luyện: ${trainingPoints.toStringAsFixed(0)}/100',
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Điểm CTXH: ${socialPoints.toStringAsFixed(1)}',
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: classColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: classColor),
                            ),
                            child: Text(
                              'Xếp loại: $classText',
                              style: TextStyle(
                                color: classColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: percent,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: AlwaysStoppedAnimation<Color>(classColor),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailScoresCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<PointsProvider>(
      builder: (context, prov, _) {
        if (prov.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final summary = prov.summary;
        final categories = <String, double>{
          'Rèn luyện': summary?.totalTrainingPoints ?? 0.0,
          'CTXH':
              prov.socialSummary?.totalSocialPoints ??
              summary?.totalSocialPoints ??
              0.0,
        };

        if (categories.values.every((v) => v == 0.0)) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('Chưa có dữ liệu chi tiết')),
            ),
          );
        }

        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children:
                categories.entries.map((e) {
                  final categoryName = e.key;
                  final score = e.value as num;
                  final percent = (score / 40).clamp(0.0, 1.0);

                  return ExpansionTile(
                    title: Text(categoryName),
                    subtitle: Text('Điểm: ${score.toStringAsFixed(1)}'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 8.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LinearProgressIndicator(
                              value: percent,
                              color: AppColors.primary,
                              backgroundColor: Colors.grey.shade200,
                              minHeight: 8,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Ghi chú: Điểm được tính theo tiêu chí $categoryName',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
          ),
        );
      },
    );
  }
}

class _ActivitiesList extends StatelessWidget {
  final String Function(DateTime) formatDate;

  const _ActivitiesList({Key? key, required this.formatDate}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<PointsProvider>(
      builder: (context, prov, _) {
        if (prov.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final training = prov.summary?.trainingActivities ?? [];
        final social =
            prov.socialSummary?.socialActivities ??
            prov.summary?.socialActivities ??
            [];

        if (training.isEmpty && social.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('Chưa có hoạt động')),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (training.isNotEmpty) ...[
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'Hoạt động rèn luyện',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(8),
                      itemCount: training.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final activity = training[i];
                        return ListTile(
                          title: Text(activity.activityTitle),
                          subtitle: Text(
                            '${activity.roleName} • ${activity.activityDate != null ? formatDate(activity.activityDate!) : ''}',
                          ),
                          trailing: Text(
                            '+${activity.pointsAwarded.toStringAsFixed(1)}',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (social.isNotEmpty) ...[
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'Hoạt động công tác xã hội',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(8),
                      itemCount: social.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final activity = social[i];
                        return ListTile(
                          title: Text(activity.activityTitle),
                          subtitle: Text(
                            '${activity.roleName} • ${activity.activityDate != null ? formatDate(activity.activityDate!) : ''}',
                          ),
                          trailing: Text(
                            '+${activity.pointsAwarded.toStringAsFixed(1)}',
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
