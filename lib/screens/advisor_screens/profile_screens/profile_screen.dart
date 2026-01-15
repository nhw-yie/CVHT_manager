import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';

import '../../../constants/app_colors.dart';
import '../../../providers/advisor_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/empty_state.dart';
import '../../../models/models.dart';
import '../../../services/api_service.dart';
import '../../../providers/activities_provider.dart';
import '../../../providers/student_management_provider.dart';
import '../../../providers/class_provider.dart';

class AdvisorProfileScreen extends StatefulWidget {
  const AdvisorProfileScreen({super.key});

  @override
  State<AdvisorProfileScreen> createState() => _AdvisorProfileScreenState();
}

class _AdvisorProfileScreenState extends State<AdvisorProfileScreen>
    with SingleTickerProviderStateMixin {
  File? _avatarFile;
  final _phoneCtrl = TextEditingController();
  bool _submitting = false;
  late AnimationController _animController;

  // Statistics cache
  int _totalStudents = 0;
  int _totalActivities = 0;
  bool _statisticsLoading = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animController.forward();

    // Fetch advisor detail if provider available and auth has id
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final prov = Provider.of<AdvisorProvider?>(context, listen: false);
      final id = auth.currentUser?.id;
      if (prov != null && id != null) {
        await prov.fetchAdvisorDetail(id);
        await prov.fetchAdvisorClasses(id);
        await _loadStatistics();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: false,
      );
      if (!mounted) return;
      if (res != null && res.files.isNotEmpty) {
        final path = res.files.single.path;
        if (path != null) {
          setState(() => _avatarFile = File(path));
        }
        messenger.showSnackBar(
          const SnackBar(content: Text('Ảnh đại diện đã chọn (chưa upload)')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Lỗi chọn ảnh: $e')));
    }
  }

  void _showEditSheet(AdvisorProvider prov, Advisor advisor) {
    _phoneCtrl.text = advisor.phoneNumber ?? '';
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
                  controller: _phoneCtrl,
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
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _submitting = true);
                        final payload = {
                          'phone_number': _phoneCtrl.text.trim(),
                        };
                        final ok = await prov.updateAdvisor(
                          advisor.advisorId,
                          payload,
                        );
                        if (!mounted) return;
                        setState(() => _submitting = false);
                        if (ok) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Cập nhật thông tin thành công'),
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Lỗi: ${prov.error ?? 'Không xác định'}',
                              ),
                            ),
                          );
                        }
                      },
                      child:
                          _submitting
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Text('Lưu'),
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

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Future<void> _loadStatistics() async {
    setState(() => _statisticsLoading = true);

    try {
      final advisorProv = Provider.of<AdvisorProvider>(context, listen: false);
      int totalStudents = 0;

      // Count students in all classes
      for (final classModel in advisorProv.classesOfAdvisor) {
        try {
          final studentsResp = await ApiService.instance.getStudentsByClass(
            classModel.classId,
          );
          final studentsData = studentsResp['data'] as List?;
          if (studentsData != null) {
            totalStudents += studentsData.length;
          }
        } catch (e) {
          // Ignore errors for individual classes
        }
      }

      // Get activities count
      int totalActivities = 0;
      try {
        final activitiesResp = await ApiService.instance.getActivities();
        final activitiesData = activitiesResp['data'] as List?;
        if (activitiesData != null) {
          totalActivities = activitiesData.length;
        }
      } catch (e) {
        // Ignore activities error
      }

      if (mounted) {
        setState(() {
          _totalStudents = totalStudents;
          _totalActivities = totalActivities;
          _statisticsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statisticsLoading = false);
      }
    }
  }

  Widget _buildClassCard(ClassModel classModel) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.class_, color: AppColors.primary, size: 20),
        ),
        title: Text(
          classModel.className,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (classModel.description != null)
              Text(
                classModel.description!,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            Text(
              'Mã lớp: ${classModel.classId}',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.people, size: 12, color: Colors.blue[700]),
                  const SizedBox(width: 4),
                  FutureBuilder<int>(
                    future: _getClassStudentCount(classModel.classId),
                    builder: (context, snapshot) {
                      return Text(
                        snapshot.data?.toString() ?? '...',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue[700],
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios, size: 12, color: Colors.grey[400]),
          ],
        ),
        onTap: () => _navigateToClassManagement(classModel),
      ),
    );
  }

  Future<int> _getClassStudentCount(int classId) async {
    try {
      final resp = await ApiService.instance.getStudentsByClass(classId);
      final data = resp['data'] as List?;
      return data?.length ?? 0;
    } catch (e) {
      return 0;
    }
  }

  Future<void> _navigateToClassManagement(ClassModel classModel) async {
    if (!mounted) return;

    try {
      // Set up providers for class management
      final studentMgmt = Provider.of<StudentManagementProvider?>(
        context,
        listen: false,
      );
      final classProv = Provider.of<ClassProvider?>(context, listen: false);

      if (studentMgmt != null) {
        // Set class filter for student management
        studentMgmt.setClassFilter(classModel.classId);

        if (classProv != null) {
          // Pre-load class students
          await classProv.fetchStudentsByClass(classModel.classId);
          await studentMgmt.fetchStudents(
            classId: classModel.classId,
            reset: true,
          );
        }
      }

      // Navigate to student management with class filter using microtask to avoid navigator lock
      if (mounted) {
        await Future.microtask(() {
          if (mounted) {
            context.push('/advisor/students/manage');
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi khi mở quản lý lớp: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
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
      if (mounted) context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    // If AdvisorProvider isn't provided by parent route, create a local instance
    final prov = Provider.of<AdvisorProvider?>(context);
    return prov == null
        ? MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AdvisorProvider()),
            ChangeNotifierProvider(create: (_) => StudentManagementProvider()),
            ChangeNotifierProvider(create: (_) => ClassProvider()),
            ChangeNotifierProvider(create: (_) => ActivitiesProvider()),
          ],
          child:
              const AdvisorProfileScreen(), // rebuild with provider available
        )
        : Consumer2<AuthProvider, AdvisorProvider>(
          builder: (ctx, auth, provider, _) {
            final adv = provider.selectedAdvisor;
            if (provider.isLoading && adv == null) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (provider.error != null && adv == null) {
              return Scaffold(
                appBar: AppBar(
                  title: const Text('Hồ sơ giảng viên'),
                  backgroundColor: AppColors.primary,
                ),
                body: EmptyState(
                  icon: Icons.error_outline,
                  message: provider.error!,
                ),
              );
            }
            if (adv == null) {
              return Scaffold(
                appBar: AppBar(
                  title: const Text('Hồ sơ giảng viên'),
                  backgroundColor: AppColors.primary,
                ),
                body: const EmptyState(
                  message: 'Không tìm thấy thông tin giảng viên',
                ),
              );
            }

            return Scaffold(
              appBar: AppBar(
                title: const Text('Hồ sơ giảng viên'),
                backgroundColor: AppColors.primary,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _showEditSheet(provider, adv),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout),
                    onPressed: () => _logout(auth),
                  ),
                ],
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with avatar
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 42,
                                backgroundColor: AppColors.primary.withOpacity(
                                  0.15,
                                ),
                                backgroundImage:
                                    _avatarFile != null
                                        ? FileImage(_avatarFile!)
                                        : (adv.avatarUrl != null &&
                                                adv.avatarUrl!.isNotEmpty
                                            ? NetworkImage(adv.avatarUrl!)
                                                as ImageProvider
                                            : null),
                                child:
                                    _avatarFile == null &&
                                            (adv.avatarUrl == null ||
                                                adv.avatarUrl!.isEmpty)
                                        ? Text(
                                          (adv.fullName).isNotEmpty
                                              ? adv.fullName[0]
                                              : 'G',
                                          style: const TextStyle(fontSize: 28),
                                        )
                                        : null,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: GestureDetector(
                                  onTap: _pickAvatar,
                                  child: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppColors.primary,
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
                                  adv.fullName,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text('Mã GV: ${adv.userCode}'),
                                const SizedBox(height: 4),
                                Text(
                                  adv.email ?? '-',
                                  style: const TextStyle(color: Colors.black54),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Personal Information Card
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Thông tin cá nhân',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ListTile(
                              leading: const Icon(Icons.person),
                              title: const Text('Họ và tên'),
                              subtitle: Text(adv.fullName),
                            ),
                            ListTile(
                              leading: const Icon(Icons.badge),
                              title: const Text('Mã giảng viên'),
                              subtitle: Text(adv.userCode),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Contact Information Card
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Thông tin liên hệ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ListTile(
                              leading: const Icon(Icons.phone),
                              title: const Text('Số điện thoại'),
                              subtitle: Text(adv.phoneNumber ?? '-'),
                            ),
                            ListTile(
                              leading: const Icon(Icons.email),
                              title: const Text('Email'),
                              subtitle: Text(adv.email ?? '-'),
                            ),
                            ListTile(
                              leading: const Icon(Icons.business),
                              title: const Text('Đơn vị'),
                              subtitle: Text(adv.unitName),
                              trailing:
                                  adv.unitType.isNotEmpty
                                      ? Chip(
                                        label: Text(
                                          adv.unitType,
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                        backgroundColor: AppColors.primary
                                            .withOpacity(0.1),
                                      )
                                      : null,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _showEditSheet(provider, adv),
                                icon: const Icon(Icons.edit),
                                label: const Text('Chỉnh sửa'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Overview Card with statistics
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Tổng quan công việc',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                IconButton(
                                  icon:
                                      _statisticsLoading
                                          ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                          : const Icon(Icons.refresh, size: 18),
                                  onPressed:
                                      _statisticsLoading
                                          ? null
                                          : _loadStatistics,
                                  tooltip: 'Làm mới thống kê',
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStatItem(
                                  'Lớp phụ trách',
                                  provider.classesOfAdvisor.length.toString(),
                                  Icons.class_,
                                  Colors.blue,
                                ),
                                _buildStatItem(
                                  'Sinh viên',
                                  _statisticsLoading
                                      ? '...'
                                      : _totalStudents.toString(),
                                  Icons.people,
                                  Colors.green,
                                ),
                                _buildStatItem(
                                  'Hoạt động',
                                  _statisticsLoading
                                      ? '...'
                                      : _totalActivities.toString(),
                                  Icons.event,
                                  Colors.orange,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Classes Card
                    if (provider.classesOfAdvisor.isNotEmpty)
                      Card(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Các lớp phụ trách',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    '${provider.classesOfAdvisor.length} lớp',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ...provider.classesOfAdvisor.map(
                                (c) => _buildClassCard(c),
                              ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        );
  }
}
