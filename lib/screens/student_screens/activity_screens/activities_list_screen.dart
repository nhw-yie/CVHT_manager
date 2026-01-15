import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../services/api_service.dart';
import '../../../utils/error_handler.dart';
import '../../../providers/activities_provider.dart';
// migrated to use Theme colors
import '../../../widgets/widgets.dart';

class StudentActivitiesScreen extends StatefulWidget {
  const StudentActivitiesScreen({Key? key}) : super(key: key);

  @override
  State<StudentActivitiesScreen> createState() =>
      _StudentActivitiesScreenState();
}

class _StudentActivitiesScreenState extends State<StudentActivitiesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _regsLoading = true;
  String? _regsError;
  List<dynamic> _registrations = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ActivitiesProvider>().fetchActivities();
      _fetchMyRegistrations();
    });
  }

  Future<void> _fetchMyRegistrations() async {
    setState(() {
      _regsLoading = true;
      _regsError = null;
    });

    try {
      final resp = await ApiService.instance.myRegistrations();
      final data = resp['data'] ?? resp;
      List regs = [];
      if (data is Map && data['registrations'] is List) {
        regs = data['registrations'] as List;
      } else if (data is List) {
        regs = data;
      }
      setState(() {
        _registrations = regs;
      });
    } catch (e) {
      setState(() {
        _regsError = ErrorHandler.mapToMessage(e);
      });
    } finally {
      setState(() {
        _regsLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoạt động'),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Xem các hoạt động đã đăng ký',
            onPressed: () => context.push('/student/my-registrations'),
            icon: const Icon(Icons.how_to_reg),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant.withOpacity(0.5),
                  width: 1,
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
              tabs: [
                const Tab(text: 'Tất cả'),
                const Tab(text: 'Sắp diễn ra'),
                Tab(
                  text:
                      _registrations.isNotEmpty
                          ? 'Đã đăng ký (${_registrations.length})'
                          : 'Đã đăng ký',
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAllActivitiesTab(),
          _buildUpcomingActivitiesTab(),
          _buildMyRegistrationsTab(),
        ],
      ),
      // Test FAB for real-time functionality
      
    );
  }

  Widget _buildAllActivitiesTab() {
    return Consumer<ActivitiesProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.activities.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.errorMessage != null) {
          return ErrorDisplay(
            message: provider.errorMessage!,
            onRetry: () => provider.fetchActivities(),
          );
        }

        if (provider.activities.isEmpty) {
          return const EmptyState(
            icon: Icons.event_busy,
            message: 'Chưa có hoạt động nào',
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.refresh(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: provider.activities.length,
            itemBuilder: (context, index) {
              final activity = provider.activities[index];
              return _buildActivityCard(activity);
            },
          ),
        );
      },
    );
  }

  Widget _buildUpcomingActivitiesTab() {
    return Consumer<ActivitiesProvider>(
      builder: (context, provider, _) {
        final upcomingActivities =
            provider.activities.where((a) {
              return a.status == 'upcoming' &&
                  (a.startTime?.isAfter(DateTime.now()) ?? false);
            }).toList();

        if (upcomingActivities.isEmpty) {
          return const EmptyState(
            icon: Icons.event_available,
            message: 'Không có hoạt động sắp diễn ra',
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.refresh(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: upcomingActivities.length,
            itemBuilder: (context, index) {
              final activity = upcomingActivities[index];
              return _buildActivityCard(activity, showRegisterButton: true);
            },
          ),
        );
      },
    );
  }

  Widget _buildMyRegistrationsTab() {
    if (_regsLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_regsError != null) {
      return ErrorDisplay(message: _regsError!, onRetry: _fetchMyRegistrations);
    }

    if (_registrations.isEmpty) {
      return const EmptyState(
        icon: Icons.event_busy,
        message: 'Bạn chưa đăng ký hoạt động nào',
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchMyRegistrations,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _registrations.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final r = _registrations[index];
          final activityIdField =
              r['activity_id'] ??
              (r['activity'] is Map ? r['activity']['activity_id'] : null);
          final activityId =
              activityIdField is int
                  ? activityIdField
                  : int.tryParse(activityIdField?.toString() ?? '');
          final title =
              r['activity_title'] ??
              (r['activity'] is Map ? r['activity']['title'] : 'Hoạt động');
          final roleName = r['role_name'] ?? '';
          final status = r['registration_status'] ?? '';
          final startTimeStr =
              r['activity_start_time'] ??
              (r['activity'] is Map ? r['activity']['start_time'] : null);
          DateTime? startTime;
          if (startTimeStr is String) {
            startTime = DateTime.tryParse(startTimeStr);
          }

          return CustomCard(
            onTap:
                activityId != null
                    ? () => context.push('/student/activities/$activityId')
                    : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title.toString(),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    _buildRegistrationStatusChip(context, status.toString()),
                  ],
                ),
                const SizedBox(height: 12),
                if (roleName.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 16,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Vai trò: ${roleName.toString()}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      startTime != null
                          ? DateFormat('dd/MM/yyyy HH:mm').format(startTime)
                          : (r['activity_location'] ?? 'Chưa xác định'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActivityCard(
    dynamic activity, {
    bool showRegisterButton = false,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final startTime = activity.startTime;
    final endTime = activity.endTime;
    final status = activity.status ?? 'upcoming';

    return CustomCard(
      margin: const EdgeInsets.only(bottom: 16),
      onTap: () => context.push('/student/activities/${activity.activityId}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  activity.title ?? '',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(context, status),
            ],
          ),
          if (activity.generalDescription != null) ...[
            const SizedBox(height: 10),
            Text(
              activity.generalDescription!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withOpacity(0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        activity.location ?? 'Chưa xác định',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        startTime != null
                            ? DateFormat('dd/MM/yyyy HH:mm').format(startTime) +
                                (endTime != null
                                    ? ' - ${DateFormat('HH:mm').format(endTime)}'
                                    : '')
                            : 'Chưa xác định',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (showRegisterButton) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _showRegisterDialog(context, activity),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.app_registration, size: 20),
                label: const Text(
                  'Đăng ký ngay',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, String status) {
    final colorScheme = Theme.of(context).colorScheme;
    Color color = colorScheme.primary;
    String label = 'Không xác định';
    IconData icon = Icons.help_outline;

    switch (status) {
      case 'upcoming':
        color = colorScheme.primary;
        label = 'Sắp diễn ra';
        icon = Icons.schedule;
        break;
      case 'ongoing':
        color = colorScheme.tertiary;
        label = 'Đang diễn ra';
        icon = Icons.play_circle_outline;
        break;
      case 'completed':
        color = Colors.green;
        label = 'Đã hoàn thành';
        icon = Icons.check_circle_outline;
        break;
      case 'cancelled':
        color = colorScheme.error;
        label = 'Đã hủy';
        icon = Icons.cancel_outlined;
        break;
      default:
        color = colorScheme.outline;
        label = 'Không xác định';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationStatusChip(BuildContext context, String status) {
    final colorScheme = Theme.of(context).colorScheme;
    Color bgColor = colorScheme.primaryContainer;
    Color textColor = colorScheme.onPrimaryContainer;

    if (status.toLowerCase().contains('approved') ||
        status.toLowerCase().contains('chấp nhận')) {
      bgColor = Colors.green.withOpacity(0.15);
      textColor = Colors.green.shade700;
    } else if (status.toLowerCase().contains('pending') ||
        status.toLowerCase().contains('chờ')) {
      bgColor = Colors.orange.withOpacity(0.15);
      textColor = Colors.orange.shade700;
    } else if (status.toLowerCase().contains('rejected') ||
        status.toLowerCase().contains('từ chối')) {
      bgColor = colorScheme.errorContainer;
      textColor = colorScheme.onErrorContainer;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: bgColor,
      ),
      child: Text(
        status,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showRegisterDialog(BuildContext context, dynamic activity) {
    context.push('/student/activities/${activity.activityId}');
  }
}
