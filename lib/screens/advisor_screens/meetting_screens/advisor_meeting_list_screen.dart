// lib/screens/advisor_screens/meeting_screens/advisor_meeting_list_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/meeting_provider.dart';
import '../../../models/meeting.dart';
import '../../../widgets/widgets.dart';
import '../../../constants/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/error_handler.dart';

class AdvisorMeetingListScreen extends StatefulWidget {
  const AdvisorMeetingListScreen({super.key});

  @override
  State<AdvisorMeetingListScreen> createState() =>
      _AdvisorMeetingListScreenState();
}

class _AdvisorMeetingListScreenState extends State<AdvisorMeetingListScreen>
    with WidgetsBindingObserver {
  String _statusFilter = 'all';
  int? _selectedMonth;
  int? _selectedYear;

  // Error handling
  bool _hasInitialLoad = false;
  DateTime? _lastErrorTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMeetings();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Clear error when app resumes to allow fresh attempts
    if (state == AppLifecycleState.resumed) {
      final provider = context.read<MeetingProvider>();
      if (provider.error != null) {
        provider.clearError();
      }
    }
  }

  Future<void> _loadMeetings() async {
    final provider = context.read<MeetingProvider>();
    final query = <String, dynamic>{};

    if (_statusFilter != 'all') {
      query['status'] = _statusFilter;
    }
    
    // Tính toán from_date và to_date từ tháng/năm đã chọn
    if (_selectedMonth != null && _selectedYear != null) {
      // Ngày đầu tháng
      final fromDate = DateTime(_selectedYear!, _selectedMonth!, 1);
      // Ngày cuối tháng
      final toDate = DateTime(_selectedYear!, _selectedMonth! + 1, 0);
      
      query['from_date'] = DateFormat('yyyy-MM-dd').format(fromDate);
      query['to_date'] = DateFormat('yyyy-MM-dd').format(toDate);
    }

    try {
      await provider.fetchMeetings(query: query.isEmpty ? null : query);
      _hasInitialLoad = true;
      _lastErrorTime = null;
    } catch (e) {
      _lastErrorTime = DateTime.now();
    }
  }

  Future<void> _handleRetry() async {
    final provider = context.read<MeetingProvider>();

    // Clear previous error
    provider.clearError();

    // Add a small delay to prevent spam clicking
    if (_lastErrorTime != null &&
        DateTime.now().difference(_lastErrorTime!).inSeconds < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chờ một chút trước khi thử lại'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    await _loadMeetings();
  }

  Future<void> _showFilterDialog() async {
    final now = DateTime.now();
    final currentMonth = _selectedMonth ?? now.month;
    final currentYear = _selectedYear ?? now.year;
    
    final months = List.generate(12, (index) => index + 1);
    final years = List.generate(11, (index) => now.year - 5 + index);
    
    int? tempMonth = currentMonth;
    int? tempYear = currentYear;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Lọc cuộc họp theo tháng/năm'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('Tháng'),
                  subtitle: Text(
                    tempMonth != null
                        ? 'Tháng ${tempMonth}'
                        : 'Chưa chọn',
                  ),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final month = await showDialog<int>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Chọn tháng'),
                        content: SizedBox(
                          width: double.maxFinite,
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: months.length,
                            itemBuilder: (context, index) {
                              final month = months[index];
                              return ListTile(
                                title: Text('Tháng $month'),
                                selected: month == tempMonth,
                                onTap: () => Navigator.pop(context, month),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                    if (month != null) {
                      setState(() {
                        tempMonth = month;
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Năm'),
                  subtitle: Text(
                    tempYear != null
                        ? 'Năm ${tempYear}'
                        : 'Chưa chọn',
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final year = await showDialog<int>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Chọn năm'),
                        content: SizedBox(
                          width: double.maxFinite,
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: years.length,
                            itemBuilder: (context, index) {
                              final year = years[index];
                              return ListTile(
                                title: Text('Năm $year'),
                                selected: year == tempYear,
                                onTap: () => Navigator.pop(context, year),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                    if (year != null) {
                      setState(() {
                        tempYear = year;
                      });
                    }
                  },
                ),
                if (tempMonth != null && tempYear != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, 
                          color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Lọc từ ${DateFormat('dd/MM/yyyy').format(DateTime(tempYear!, tempMonth!, 1))} đến ${DateFormat('dd/MM/yyyy').format(DateTime(tempYear!, tempMonth! + 1, 0))}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() {
                  tempMonth = null;
                  tempYear = null;
                });
              },
              child: const Text('Xóa bộ lọc'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            TextButton(
              onPressed: () {
                this.setState(() {
                  _selectedMonth = tempMonth;
                  _selectedYear = tempYear;
                });
                Navigator.pop(context);
                _loadMeetings();
              },
              child: const Text('Áp dụng'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Meeting meeting) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xác nhận xóa'),
            content: Text('Bạn có chắc muốn xóa cuộc họp "${meeting.title}"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text('Xóa'),
              ),
            ],
          ),
    );

    if (confirmed == true && mounted) {
      final provider = context.read<MeetingProvider>();
      final success = await provider.deleteMeeting(meeting.meetingId);

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Xóa cuộc họp thành công')),
          );
        } else {
          ErrorHandler.showSnack(context, provider.error ?? 'Có lỗi xảy ra');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: 'Quản lý cuộc họp',
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // Clear error state before refresh
          final provider = context.read<MeetingProvider>();
          provider.clearError();
          await _loadMeetings();
        },
        child: Consumer<MeetingProvider>(
          builder: (context, provider, _) {
            if (provider.isLoading &&
                provider.meetings.isEmpty &&
                !_hasInitialLoad) {
              return const LoadingIndicator();
            }

            if (provider.error != null) {
              return ErrorDisplay(
                message: provider.error!,
                onRetry: _handleRetry,
              );
            }

            if (provider.meetings.isEmpty) {
              return EmptyState(
                icon: Icons.event_busy,
                message: 'Chưa có cuộc họp nào',
                actionLabel: 'Tạo cuộc họp',
                onAction: () => context.push('/advisor/meetings/create'),
              );
            }

            return Column(
              children: [
                _buildFilterChips(),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: provider.meetings.length,
                    itemBuilder: (context, index) {
                      return _buildMeetingCard(provider.meetings[index]);
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/advisor/meetings/create'),
        icon: const Icon(Icons.add),
        label: const Text('Tạo cuộc họp'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip('all', 'Tất cả', Icons.list),
            const SizedBox(width: AppSpacing.sm),
            _buildFilterChip('scheduled', 'Sắp diễn ra', Icons.schedule),
            const SizedBox(width: AppSpacing.sm),
            _buildFilterChip('completed', 'Đã hoàn thành', Icons.check_circle),
            const SizedBox(width: AppSpacing.sm),
            _buildFilterChip('cancelled', 'Đã hủy', Icons.cancel),
            if (_selectedMonth != null && _selectedYear != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Chip(
                avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                label: Text(
                  'Tháng ${_selectedMonth}/${_selectedYear}',
                  style: TextStyle(color: AppColors.primary),
                ),
                backgroundColor: AppColors.primary.withOpacity(0.1),
                deleteIcon: Icon(Icons.close, size: 16, color: AppColors.primary),
                onDeleted: () {
                  setState(() {
                    _selectedMonth = null;
                    _selectedYear = null;
                  });
                  _loadMeetings();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, IconData icon) {
    final isSelected = _statusFilter == value;
    return FilterChip(
      selected: isSelected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 16), const SizedBox(width: 4), Text(label)],
      ),
      onSelected: (selected) async {
        setState(() {
          _statusFilter = value;
        });
        // Use await to handle errors properly
        await _loadMeetings();
      },
      backgroundColor: Colors.white,
      selectedColor: AppColors.primary.withOpacity(0.2),
      checkmarkColor: AppColors.primary,
    );
  }

  Widget _buildMeetingCard(Meeting meeting) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: CustomCard(
        onTap: () {
          context.push('/advisor/meetings/${meeting.meetingId}');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    meeting.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusBadge(label: _getStatusLabel(meeting.status)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _buildInfoRow(
              Icons.calendar_today,
              DateFormat('dd/MM/yyyy HH:mm').format(meeting.meetingTime),
            ),
            if (meeting.location != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _buildInfoRow(Icons.location_on, meeting.location!),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(Icons.edit, size: 20, color: AppColors.primary),
                  onPressed: () {
                    context.push('/advisor/meetings/edit/${meeting.meetingId}');
                  },
                  tooltip: 'Chỉnh sửa',
                ),
                IconButton(
                  icon: Icon(Icons.people, size: 20, color: AppColors.primary),
                  onPressed: () {
                    context.push(
                      '/advisor/meetings/${meeting.meetingId}/attendance',
                    );
                  },
                  tooltip: 'Điểm danh',
                ),
                IconButton(
                  icon: Icon(Icons.delete, size: 20, color: AppColors.error),
                  onPressed: () => _confirmDelete(meeting),
                  tooltip: 'Xóa',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
          ),
        ),
      ],
    );
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'scheduled':
        return 'Sắp diễn ra';
      case 'completed':
        return 'Đã hoàn thành';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status;
    }
  }
}
