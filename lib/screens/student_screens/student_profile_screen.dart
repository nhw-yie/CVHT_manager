import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../models/student_detail_model.dart';
import '../../services/api_service.dart';
import '../../utils/error_handler.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({Key? key}) : super(key: key);

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen>
    with SingleTickerProviderStateMixin {
  File? _avatarFile;
  bool _notificationsEnabled = true;
  late AnimationController _animController;

  bool _isLoading = true;
  String? _error;
  StudentDetail? _detail;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadProfile());
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final auth = Provider.of<AuthProvider>(context, listen: false);
    try {
      // Lấy thông tin user hiện tại trước
      final currentUserResp = await ApiService.instance.me();
      final currentUserData = currentUserResp['data'] ?? currentUserResp;

      int? studentId;
      // Xác định student ID
      if (currentUserData is Map<String, dynamic>) {
        studentId = currentUserData['student_id'] ?? currentUserData['id'];
      }

      // Nếu chưa có studentId, lấy từ currentUser
      if (studentId == null && auth.currentUser?.id != null) {
        studentId = auth.currentUser!.id;
      }

      if (studentId != null) {
        // Gọi API lấy thông tin chi tiết sinh viên
        final resp = await ApiService.instance.getStudentById(studentId);
        final data = resp['data'] ?? resp;
        if (data is Map<String, dynamic>) {
          _detail = StudentDetail.fromJson(data);
        }
      } else {
        throw Exception('Không tìm thấy ID sinh viên');
      }
    } catch (e) {
      _error = ErrorHandler.mapToMessage(e);
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
        });
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final res = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: false,
      );
      if (res != null && res.files.isNotEmpty) {
        final path = res.files.single.path;
        if (path != null) setState(() => _avatarFile = File(path));
        messenger.showSnackBar(
          const SnackBar(content: Text('Ảnh đại diện đã chọn (chưa upload)')),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi chọn ảnh: $e')));
    }
  }

  void _showEditProfileSheet(AuthProvider auth) {
    final currentUser = auth.currentUser;
    final nameCtrl = TextEditingController(text: currentUser?.fullName ?? '');
    final emailCtrl = TextEditingController(text: currentUser?.email ?? '');
    final phoneCtrl = TextEditingController(
      text: currentUser?.phoneNumber ?? '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Chỉnh sửa thông tin',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Họ và tên'),
                ),
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Số điện thoại'),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Hủy'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã lưu (cập nhật cục bộ)'),
                            ),
                          );
                      },
                      child: const Text('Lưu'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Đổi mật khẩu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mật khẩu cũ'),
              ),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xác nhận'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yêu cầu đổi mật khẩu đã gửi')),
        );
    }
  }

  Future<void> _logout(AuthProvider auth) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Đăng xuất'),
          content: const Text('Bạn có chắc muốn đăng xuất?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Đăng xuất',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (sure == true) {
      await auth.logout();
      if (!mounted) return;
      context.go('/');
    }
  }

  Widget _buildHeader(AuthProvider auth) {
    final student = _detail?.student;
    final currentUser = auth.currentUser;
    final name = student?.fullName ?? currentUser?.fullName ?? 'Sinh viên';
    final mssv = student?.userCode ?? currentUser?.userCode ?? '-';
    final clazz = _detail?.classInfo?.className ?? '-';
    final email = student?.email ?? currentUser?.email ?? '-';
    final avatarUrl = student?.avatarUrl ?? currentUser?.avatarUrl;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 42,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primary.withOpacity(0.15),
                child:
                    _avatarFile == null
                        ? (avatarUrl != null && avatarUrl.isNotEmpty
                            ? ClipOval(
                              child: Image.network(
                                avatarUrl,
                                width: 84,
                                height: 84,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Text(
                                    name.isNotEmpty ? name[0] : 'S',
                                    style: const TextStyle(fontSize: 28),
                                  );
                                },
                              ),
                            )
                            : Text(
                              name.isNotEmpty ? name[0] : 'S',
                              style: const TextStyle(fontSize: 28),
                            ))
                        : ClipOval(
                          child: Image.file(
                            _avatarFile!,
                            width: 84,
                            height: 84,
                            fit: BoxFit.cover,
                          ),
                        ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: _pickAvatar,
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: const Icon(
                      Icons.edit,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text('MSSV: $mssv'),
                const SizedBox(height: 4),
                Text('Lớp: $clazz'),
                const SizedBox(height: 4),
                Text(
                  'Email: $email',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard() {
    final cpa4 = _detail?.currentCpa4 ?? 0.0;
    final cpa10 = _detail?.currentCpa10 ?? 0.0;
    final gpa4 = _detail?.currentGpa4 ?? 0.0;
    final gpa10 = _detail?.currentGpa10 ?? 0.0;
    final trainingPoint = _detail?.currentTrainingPoint ?? 0;
    final socialPoint = _detail?.currentSocialPoint ?? 0;
    final outcome = _detail?.currentOutcome ?? 'Chưa có dữ liệu';

    final percent = (cpa4 / 4.0).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tổng quan học tập',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 80,
                            height: 80,
                            child: CircularProgressIndicator(
                              value: percent * _animController.value,
                              strokeWidth: 6,
                              backgroundColor: Colors.grey[300],
                              valueColor: AlwaysStoppedAnimation<Color>(
                                percent >= 0.8
                                    ? Colors.green
                                    : percent >= 0.6
                                    ? Colors.orange
                                    : Colors.red,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                cpa4.toStringAsFixed(2),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const Text('CPA', style: TextStyle(fontSize: 10)),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('CPA (Thang 4)'),
                          Text(
                            cpa4.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('CPA (Thang 10)'),
                          Text(
                            cpa10.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('GPA Học kỳ'),
                          Text(
                            gpa10.toStringAsFixed(2),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Điểm rèn luyện'),
                          Text(
                            '$trainingPoint/100',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color:
                                  trainingPoint >= 80
                                      ? Colors.green
                                      : trainingPoint >= 65
                                      ? Colors.orange
                                      : Colors.red,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Kết quả: $outcome',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailSections() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          _buildSemesterReportsSection(),
          const SizedBox(height: 12),
          _buildCourseGradesSection(),
          const SizedBox(height: 12),
          _buildAcademicWarningsSection(),
        ],
      ),
    );
  }

  Widget _buildSemesterReportsSection() {
    if (_detail?.reports.isEmpty ?? true) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              const Text(
                'Báo cáo học kỳ',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text('Chưa có báo cáo học kỳ nào.'),
            ],
          ),
        ),
      );
    }

    return ExpansionTile(
      title: Text('Báo cáo học kỳ (${_detail!.reports.length})'),
      children:
          _detail!.reports.map((report) {
            final semesterName = 'Học kỳ ${report.semesterId}';
            final academicYear =
                '2024-2025'; // Tạm thời hard-code, nên lấy từ API

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$semesterName - $academicYear',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('GPA:'),
                        Text('${report.gpa?.toStringAsFixed(2) ?? '0.00'}/10'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('CPA:'),
                        Text(
                          '${report.cpa10Scale?.toStringAsFixed(2) ?? '0.00'}/10',
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Tín chỉ đăng kí:'),
                        Text('${report.creditsRegistered}'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Tín chỉ đậu:'),
                        Text('${report.creditsPassed}'),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Điểm rèn luyện:'),
                        Text('${report.trainingPointSummary}/100'),
                      ],
                    ),
                    if (report.outcome?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          'Kết quả: ${report.outcome}',
                          style: TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
    );
  }

  Widget _buildCourseGradesSection() {
    if (_detail?.courseGrades.isEmpty ?? true) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              const Text(
                'Điểm các môn học',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text('Chưa có điểm môn học nào.'),
            ],
          ),
        ),
      );
    }

    // Nhóm điểm theo học kỳ
    Map<int, List<CourseGrade>> gradesBySemester = {};
    for (var grade in _detail!.courseGrades) {
      gradesBySemester[grade.semesterId] ??= [];
      gradesBySemester[grade.semesterId]!.add(grade);
    }

    return ExpansionTile(
      title: Text('Điểm các môn học (${_detail!.courseGrades.length})'),
      children:
          gradesBySemester.entries.map((entry) {
            final semesterId = entry.key;
            final grades = entry.value;
            final semesterName = 'Học kỳ $semesterId';

            return ExpansionTile(
              title: Text(semesterName),
              children:
                  grades.map((grade) {
                    final courseName =
                        grade.course?['course_name'] ?? 'Môn học';
                    final courseCode = grade.course?['course_code'] ?? '';
                    final credits = grade.course?['credits'] ?? 0;

                    return ListTile(
                      title: Text('$courseCode - $courseName'),
                      subtitle: Text(
                        '$credits tín chỉ - Trạng thái: ${grade.status}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            grade.gradeValue,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color:
                                  grade.status == 'passed'
                                      ? Colors.green
                                      : Colors.red,
                            ),
                          ),
                          Text(
                            grade.gradeLetter,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
            );
          }).toList(),
    );
  }

  Widget _buildAcademicWarningsSection() {
    if (_detail?.academicWarnings.isEmpty ?? true) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              const Text(
                'Thông báo học tập',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text('Không có thông báo học tập nào.'),
            ],
          ),
        ),
      );
    }

    return ExpansionTile(
      title: Text('Thông báo học tập (${_detail!.academicWarnings.length})'),
      children:
          _detail!.academicWarnings.map((warning) {
            final advisorName = 'Cố vấn'; // Tạm thời hard-code
            final semesterName = 'Học kỳ ${warning.semesterId}';
            final createdAt = DateTime.tryParse(warning.createdAt);

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      warning.title,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Học kỳ: $semesterName',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 8),
                    Text(warning.content),
                    if (warning.advice?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Lời khuyên: ${warning.advice}',
                        style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Cố vấn: $advisorName',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        if (createdAt != null)
                          Text(
                            '${createdAt.day}/${createdAt.month}/${createdAt.year}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ sinh viên'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        actions: [
          IconButton(
            onPressed: () => _showEditProfileSheet(auth),
            icon: const Icon(Icons.edit),
          ),
          IconButton(
            onPressed: () => _logout(auth),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    TextButton(
                      onPressed: _loadProfile,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              )
              : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(auth),
                    Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Thông tin cá nhân',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            ListTile(
                              title: const Text('Email'),
                              subtitle: Text(
                                _detail?.student?.email ??
                                    auth.currentUser?.email ??
                                    '-',
                              ),
                            ),
                            ListTile(
                              title: const Text('Số điện thoại'),
                              subtitle: Text(
                                _detail?.student?.phoneNumber ??
                                    auth.currentUser?.phoneNumber ??
                                    '-',
                              ),
                            ),
                            ListTile(
                              title: const Text('Cố vấn học tập (CVHT)'),
                              subtitle: Text(
                                // Lấy thông tin cố vấn từ class data hoặc fallback thành ID
                                (() {
                                  final classData = _detail?.classInfo;
                                  if (classData != null) {
                                    // Thử lấy thông tin từ raw JSON response
                                    final classJson =
                                        _detail?.toJson()?['class'];
                                    if (classJson is Map<String, dynamic>) {
                                      final advisor = classJson['advisor'];
                                      if (advisor is Map<String, dynamic>) {
                                        return advisor['full_name'] ?? '-';
                                      }
                                    }
                                    // Fallback thành advisor ID nếu không có nested data
                                    return classData.advisorId?.toString() ??
                                        '-';
                                  }
                                  return '-';
                                })(),
                              ),
                            ),
                            ListTile(
                              title: const Text('Khoa'),
                              subtitle: Text(
                                // Lấy thông tin khoa tương tự
                                (() {
                                  final classData = _detail?.classInfo;
                                  if (classData != null) {
                                    // Thử lấy thông tin từ raw JSON response
                                    final classJson =
                                        _detail?.toJson()?['class'];
                                    if (classJson is Map<String, dynamic>) {
                                      final faculty = classJson['faculty'];
                                      if (faculty is Map<String, dynamic>) {
                                        return faculty['unit_name'] ?? '-';
                                      }
                                    }
                                    // Fallback thành faculty ID nếu không có nested data
                                    return classData.facultyId?.toString() ??
                                        '-';
                                  }
                                  return '-';
                                })(),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => _showEditProfileSheet(auth),
                                child: const Text('Chỉnh sửa'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildOverviewCard(),
                    _buildDetailSections(),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
      bottomSheet: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(Icons.notifications),
                  const SizedBox(width: 8),
                  const Text('Cài đặt thông báo'),
                  const Spacer(),
                  Switch(
                    value: _notificationsEnabled,
                    onChanged: (v) => setState(() => _notificationsEnabled = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _changePassword(),
        label: const Text('Đổi mật khẩu'),
      ),
    );
  }
}
