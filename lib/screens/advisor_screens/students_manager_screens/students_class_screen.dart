import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/class_provider.dart';
import '../../../providers/student_management_provider.dart';
// import '../../../constants/app_colors.dart'; // Using Theme colors instead

class StudentsClassScreen extends StatefulWidget {
  const StudentsClassScreen({Key? key}) : super(key: key);

  @override
  State<StudentsClassScreen> createState() => _StudentsClassScreenState();
}

class _StudentsClassScreenState extends State<StudentsClassScreen> {
  int? _loadingClassId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final classProv = context.read<ClassProvider>();
      if (classProv.classes.isEmpty) classProv.fetchClasses(reset: true);
    });
  }

  Future<void> _openForClass(int? classId) async {
    if (!mounted || _loadingClassId != null) return;

    setState(() {
      _loadingClassId = classId;
    });

    final studentMgmt = context.read<StudentManagementProvider>();
    final classProv = context.read<ClassProvider>();

    try {
      // Set provider filter so management screen loads correctly
      studentMgmt.setClassFilter(classId);

      if (classId != null) {
        // Preload class students for class-scoped view
        await classProv.fetchStudentsByClass(classId);
        // Optionally preload students list for management provider
        await studentMgmt.fetchStudents(classId: classId, reset: true);
      } else {
        // Load all students
        await studentMgmt.fetchStudents(reset: true);
      }

      // Navigate to management screen using a delayed execution to avoid navigator lock
      if (mounted) {
        setState(() {
          _loadingClassId = null;
        });
        await Future.microtask(() {
          if (mounted) {
            context.push('/advisor/students/manage');
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingClassId = null;
        });
      }
      // Show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text('Lỗi: $e')),
              ],
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Chọn lớp'), elevation: 0),
      body: Consumer<ClassProvider>(
        builder: (context, classProv, _) {
          if (classProv.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (classProv.classes.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.class_outlined,
                    size: 80,
                    color: colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Không có lớp để hiển thị',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => classProv.fetchClasses(reset: true),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tải lại'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => classProv.fetchClasses(reset: true),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: classProv.classes.length,
              itemBuilder: (context, index) {
                final c = classProv.classes[index];
                return _buildClassCard(context, c);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildClassCard(BuildContext context, dynamic classItem) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLoading = _loadingClassId == classItem.classId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: colorScheme.outlineVariant.withOpacity(0.5),
          width: 1,
        ),
      ),
      child: InkWell(
        onTap: isLoading ? null : () => _openForClass(classItem.classId),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon container with gradient
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primaryContainer,
                      colorScheme.primary.withOpacity(0.8),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.class_,
                  color: colorScheme.onPrimaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              // Class info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      classItem.className,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.tag,
                          size: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Mã lớp: ${classItem.classId}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Arrow icon or loading indicator
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child:
                    isLoading
                        ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.primary,
                          ),
                        )
                        : Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: colorScheme.primary,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
