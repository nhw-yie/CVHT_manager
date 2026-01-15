import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/advisor_activities_provider.dart';
import '../../../providers/class_provider.dart';
// removed unused models import
import '../../../constants/app_colors.dart';
import '../../../widgets/widgets.dart';
import '../../../utils/error_handler.dart';

class CreateActivityScreen extends StatefulWidget {
  final int? activityId; // null = create, non-null = edit

  const CreateActivityScreen({Key? key, this.activityId}) : super(key: key);

  @override
  State<CreateActivityScreen> createState() => _CreateActivityScreenState();
}

class _CreateActivityScreenState extends State<CreateActivityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  DateTime? _startTime;
  DateTime? _endTime;
  String _status = 'upcoming';
  final Set<int> _selectedClasses = {};

  // Roles
  final List<Map<String, dynamic>> _roles = [];

  bool _isLoading = false;
  bool _isEditMode = false;

  @override
  void initState() {
    super.initState();
    _isEditMode = widget.activityId != null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ClassProvider>().fetchClasses(reset: true);
      if (_isEditMode) {
        _loadActivityData();
      } else {
        _addDefaultRole();
      }
    });
  }

  Future<void> _loadActivityData() async {
    setState(() => _isLoading = true);

    try {
      await context.read<ActivitiesProvider>().fetchDetail(widget.activityId!);
      final activity = context.read<ActivitiesProvider>().selected;

      if (activity != null) {
        _titleController.text = activity.title;
        _descriptionController.text = activity.generalDescription ?? '';
        _locationController.text = activity.location ?? '';
        _startTime = activity.startTime;
        _endTime = activity.endTime;
        _status = activity.status ?? 'upcoming';

        // TODO: Load selected classes and roles
      }
    } catch (e) {
      if (mounted) {
        ErrorHandler.showSnack(context, e);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _addDefaultRole() {
    _roles.add({
      'role_name': 'Thành viên',
      'description': 'Tham gia hoạt động',
      'requirements': '',
      'points_awarded': 5,
      'point_type': 'ctxh',
      'max_slots': null,
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Sửa hoạt động' : 'Tạo hoạt động mới'),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildBasicInfoSection(),
                    const SizedBox(height: 24),
                    _buildTimeSection(),
                    const SizedBox(height: 24),
                    _buildClassSelectionSection(),
                    const SizedBox(height: 24),
                    _buildRolesSection(),
                    const SizedBox(height: 24),
                    _buildSubmitButton(),
                  ],
                ),
              ),
    );
  }

  Widget _buildBasicInfoSection() {
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thông tin cơ bản',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          CustomTextField(
            label: 'Tên hoạt động *',
            controller: _titleController,
            validator:
                (v) =>
                    v?.isEmpty ?? true ? 'Vui lòng nhập tên hoạt động' : null,
          ),
          const SizedBox(height: 16),
          CustomTextField(
            label: 'Mô tả',
            controller: _descriptionController,
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          CustomTextField(label: 'Địa điểm', controller: _locationController),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _status,
            decoration: const InputDecoration(
              labelText: 'Trạng thái',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'upcoming', child: Text('Sắp diễn ra')),
              DropdownMenuItem(value: 'ongoing', child: Text('Đang diễn ra')),
              DropdownMenuItem(
                value: 'completed',
                child: Text('Đã hoàn thành'),
              ),
              DropdownMenuItem(value: 'cancelled', child: Text('Đã hủy')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _status = value);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimeSection() {
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thời gian',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildDateTimePicker(
            label: 'Thời gian bắt đầu *',
            value: _startTime,
            onChanged: (dt) => setState(() => _startTime = dt),
          ),
          const SizedBox(height: 16),
          _buildDateTimePicker(
            label: 'Thời gian kết thúc',
            value: _endTime,
            onChanged: (dt) => setState(() => _endTime = dt),
          ),
        ],
      ),
    );
  }

  Widget _buildDateTimePicker({
    required String label,
    required DateTime? value,
    required Function(DateTime) onChanged,
  }) {
    return InkWell(
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime.now(),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );

        if (date != null && mounted) {
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(value ?? DateTime.now()),
          );

          if (time != null) {
            onChanged(
              DateTime(date.year, date.month, date.day, time.hour, time.minute),
            );
          }
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(
          value != null
              ? DateFormat('dd/MM/yyyy HH:mm').format(value)
              : 'Chọn thời gian',
        ),
      ),
    );
  }

  Widget _buildClassSelectionSection() {
    return Consumer<ClassProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn lớp tham gia *',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              if (provider.classes.isEmpty)
                const Text('Không có lớp nào')
              else
                ...provider.classes.map((cls) {
                  final isSelected = _selectedClasses.contains(cls.classId);
                  return CheckboxListTile(
                    title: Text(cls.className),
                    value: isSelected,
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selectedClasses.add(cls.classId);
                        } else {
                          _selectedClasses.remove(cls.classId);
                        }
                      });
                    },
                  );
                }).toList(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRolesSection() {
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Vai trò trong hoạt động *',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle),
                onPressed: () {
                  setState(() {
                    _roles.add({
                      'role_name': 'Vai trò ${_roles.length + 1}',
                      'description': 'Mô tả vai trò',
                      'requirements': '',
                      'points_awarded': 5,
                      'point_type': 'ctxh',
                      'max_slots': null,
                    });
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._roles.asMap().entries.map((entry) {
            final index = entry.key;
            return _buildRoleItem(index);
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildRoleItem(int index) {
    final role = _roles[index];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Vai trò ${index + 1}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (_roles.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () {
                      setState(() => _roles.removeAt(index));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: role['role_name'],
              decoration: const InputDecoration(
                labelText: 'Tên vai trò *',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => role['role_name'] = v.trim(),
              validator: (v) {
                if (v?.trim().isEmpty ?? true) {
                  return 'Vui lòng nhập tên vai trò';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: role['description'],
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
              onChanged: (v) => role['description'] = v.trim(),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: role['points_awarded'].toString(),
                    decoration: const InputDecoration(
                      labelText: 'Điểm *',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final points = int.tryParse(v.trim());
                      if (points != null && points >= 0 && points <= 100) {
                        role['points_awarded'] = points;
                      } else {
                        role['points_awarded'] = 0;
                      }
                    },
                    validator: (v) {
                      final points = int.tryParse(v?.trim() ?? '');
                      if (points == null) {
                        return 'Điểm phải là số';
                      }
                      if (points < 0 || points > 100) {
                        return 'Điểm từ 0-100';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: role['point_type'],
                    decoration: const InputDecoration(
                      labelText: 'Loại điểm',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'ctxh', child: Text('CTXH')),
                      DropdownMenuItem(
                        value: 'ren_luyen',
                        child: Text('Rèn luyện'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) role['point_type'] = v;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: role['max_slots']?.toString() ?? '',
              decoration: const InputDecoration(
                labelText: 'Số lượng tối đa (để trống nếu không giới hạn)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              onChanged: (v) {
                final trimmed = v.trim();
                if (trimmed.isEmpty) {
                  role['max_slots'] = null;
                } else {
                  final slots = int.tryParse(trimmed);
                  if (slots != null && slots > 0) {
                    role['max_slots'] = slots;
                  } else {
                    role['max_slots'] = null;
                  }
                }
              },
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isNotEmpty) {
                  final slots = int.tryParse(trimmed);
                  if (slots == null || slots <= 0) {
                    return 'Số lượng phải > 0';
                  }
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return CustomButton(
      onPressed: _isLoading ? null : _handleSubmit,
      isLoading: _isLoading,
      child: Text(_isEditMode ? 'Cập nhật' : 'Tạo hoạt động'),
    );
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    // Enhanced validation
    if (_titleController.text.trim().isEmpty) {
      ErrorHandler.showSnack(context, 'Vui lòng nhập tên hoạt động');
      return;
    }

    if (_startTime == null) {
      ErrorHandler.showSnack(context, 'Vui lòng chọn thời gian bắt đầu');
      return;
    }

    // Validate start time is not in the past (allow some buffer)
    if (_startTime!.isBefore(
      DateTime.now().subtract(const Duration(hours: 1)),
    )) {
      ErrorHandler.showSnack(
        context,
        'Thời gian bắt đầu không thể trong quá khứ',
      );
      return;
    }

    // Validate end time if provided
    if (_endTime != null && _endTime!.isBefore(_startTime!)) {
      ErrorHandler.showSnack(
        context,
        'Thời gian kết thúc phải sau thời gian bắt đầu',
      );
      return;
    }

    if (_selectedClasses.isEmpty) {
      ErrorHandler.showSnack(context, 'Vui lòng chọn ít nhất một lớp');
      return;
    }

    if (_roles.isEmpty) {
      ErrorHandler.showSnack(context, 'Vui lòng thêm ít nhất một vai trò');
      return;
    }

    // Validate that all roles have required fields
    final hasInvalidRoles = _roles.any(
      (role) => role['role_name']?.toString().trim().isEmpty == true,
    );

    if (hasInvalidRoles) {
      ErrorHandler.showSnack(context, 'Vui lòng nhập tên cho tất cả vai trò');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Validate and clean roles
      final validRoles =
          _roles
              .where((role) {
                final roleName = role['role_name']?.toString().trim() ?? '';
                final pointsAwarded = role['points_awarded'];
                return roleName.isNotEmpty &&
                    pointsAwarded is int &&
                    pointsAwarded >= 0 &&
                    pointsAwarded <= 100;
              })
              .map((role) {
                final maxSlots = role['max_slots'];
                final description =
                    role['description']?.toString().trim() ?? '';
                final requirements =
                    role['requirements']?.toString().trim() ?? '';

                final roleData = {
                  'role_name': role['role_name']?.toString().trim() ?? '',
                  'points_awarded': role['points_awarded'] as int,
                  'point_type': role['point_type']?.toString() ?? 'ctxh',
                };

                // Only add description if not empty
                if (description.isNotEmpty) {
                  roleData['description'] = description;
                }

                // Only add requirements if not empty
                if (requirements.isNotEmpty) {
                  roleData['requirements'] = requirements;
                }

                // Only add max_slots if valid number
                if (maxSlots != null && maxSlots is int && maxSlots > 0) {
                  roleData['max_slots'] = maxSlots;
                }

                return roleData;
              })
              .toList();

      if (validRoles.isEmpty) {
        ErrorHandler.showSnack(
          context,
          'Vui lòng thêm ít nhất một vai trò với tên và điểm hợp lệ',
        );
        setState(() => _isLoading = false);
        return;
      }

      // Format timestamps properly for Laravel backend
      final startTimeFormatted = DateFormat(
        'yyyy-MM-dd HH:mm:ss',
      ).format(_startTime!);
      final endTimeFormatted =
          _endTime != null
              ? DateFormat('yyyy-MM-dd HH:mm:ss').format(_endTime!)
              : null;

      final payload = {
        'title': _titleController.text.trim(),
        'general_description':
            _descriptionController.text.trim().isEmpty
                ? null
                : _descriptionController.text.trim(),
        'location':
            _locationController.text.trim().isEmpty
                ? null
                : _locationController.text.trim(),
        'start_time': startTimeFormatted,
        if (endTimeFormatted != null) 'end_time': endTimeFormatted,
        'status': _status,
        'organizer_unit_id':
            1, // Default organizer unit - should be configurable
        'class_ids': _selectedClasses.toList(),
        'roles': validRoles,
        'disable_notifications':
            true, // Temporarily disable Firebase notifications to avoid server error
      };

      if (kDebugMode) {
        print('🎯 Submitting activity payload:');
        print('📋 Title: ${payload['title']}');
        print('📋 Classes: ${payload['class_ids']}');
        print('📋 Roles count: ${validRoles.length}');
        print('📋 Start time: ${payload['start_time']}');
        print('📋 Organizer unit: ${payload['organizer_unit_id']}');
        print(
          '📋 Roles detail: ${validRoles.map((r) => '${r['role_name']}(${r['points_awarded']}pts)').join(', ')}',
        );
        print('📋 Full payload: $payload');
      }

      final provider = context.read<ActivitiesProvider>();
      bool success;

      if (_isEditMode) {
        success = await provider.updateActivity(widget.activityId!, payload);
      } else {
        success = await provider.createActivity(payload);
      }

      if (success && mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditMode
                  ? 'Cập nhật hoạt động thành công'
                  : 'Tạo hoạt động thành công',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      } else if (mounted) {
        final errorMsg = provider.errorMessage ?? 'Có lỗi xảy ra';
        if (kDebugMode) {
          print('❌ Submit failed: $errorMsg');
          print('📋 Last payload: $payload');
        }

        // Show more specific error message
        String displayError = errorMsg;
        if (errorMsg.contains('500')) {
          displayError =
              'Lỗi server (500). Có thể do:\n'
              '• Thiếu organizer_unit_id\n'
              '• Format thời gian không đúng\n'
              '• Validation backend thất bại\n'
              '• Lỗi database\n\n'
              'Payload gửi: ${payload.keys.join(', ')}';
        } else if (errorMsg.contains('422')) {
          displayError =
              'Dữ liệu không hợp lệ (422):\n'
              '• Tên: "${_titleController.text.trim()}"\n'
              '• Lớp: ${_selectedClasses.length} lớp\n'
              '• Vai trò: ${validRoles.length} vai trò\n'
              '• Thời gian: ${payload['start_time']}';
        } else if (errorMsg.contains('401') || errorMsg.contains('403')) {
          displayError =
              'Không có quyền (${errorMsg.contains('401') ? '401' : '403'}).\n'
              'Vui lòng đăng nhập lại.';
        } else if (errorMsg.contains('Network') ||
            errorMsg.contains('connection')) {
          displayError =
              'Lỗi kết nối mạng.\n'
              'API: http://192.168.0.220:8000/api/activities\n'
              'Vui lòng kiểm tra server và thử lại.';
        }

        ErrorHandler.showSnack(context, displayError);
      }
    } catch (e) {
      if (mounted) {
        ErrorHandler.showSnack(context, e);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
