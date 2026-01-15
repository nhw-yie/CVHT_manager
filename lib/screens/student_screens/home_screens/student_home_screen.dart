import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/meeting_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/notification_provider_student.dart';
import '../../../providers/points_provider.dart';
import '../../../providers/enhanced_points_provider.dart';
import '../../../services/firebase_messaging_service.dart';
import '../../../models/models.dart';
import '../../../services/api_service.dart';

class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({Key? key}) : super(key: key);

  static const List<_FeatureItem> _features = [
    _FeatureItem(
      'Thông báo',
      Icons.notifications,
      '/notifications',
      Colors.blue,
    ),
    _FeatureItem('Điểm số', Icons.grade, '/student/points', Colors.green),
    _FeatureItem('Hoạt động', Icons.event, '/activities', Colors.orange),
    _FeatureItem('Họp lớp', Icons.people, '/student/meetings', Colors.purple),
    _FeatureItem('Chat CVHT', Icons.chat, '/messages', Colors.teal),
    _FeatureItem('Lịch', Icons.calendar_month, '/calendar', Colors.pink),
  ];

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen>
    with WidgetsBindingObserver {
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Stop polling when leaving home
    try {
      context.read<NotificationsProvider>().stopPolling();
      context.read<MeetingProvider>().stopMeetingPolling();
    } catch (_) {}
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // Start polling when app becomes active
        _startPolling();
        break;
      case AppLifecycleState.paused:
        // Stop polling when app goes to background
        _stopPolling();
        break;
      default:
        break;
    }
  }

  void _startPolling() {
    try {
      context.read<NotificationsProvider>().startPolling();
      context.read<MeetingProvider>().startMeetingPolling();

      // Initialize FCM if not already done
      _initializeFirebaseMessagingIfNeeded();
    } catch (_) {}
  }

  Future<void> _initializeFirebaseMessagingIfNeeded() async {
    try {
      // FCM is already initialized in AuthProvider after login,
      // but this provides a fallback initialization
      if (FirebaseMessagingService.instance.fcmToken == null) {
        await FirebaseMessagingService.instance.initialize();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('FCM init fallback error: $e');
    }
  }

  void _stopPolling() {
    try {
      context.read<NotificationsProvider>().stopPolling();
      context.read<MeetingProvider>().stopMeetingPolling();
    } catch (_) {}
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          final notifProv = Provider.of<NotificationsProvider>(
            context,
            listen: false,
          );
          notifProv.fetchAll();
          notifProv.fetchUnread();
        } catch (_) {}

        try {
          final meetingProv = Provider.of<MeetingProvider>(
            context,
            listen: false,
          );
          meetingProv.fetchMeetings();
        } catch (_) {}

        try {
          final pointsProv = Provider.of<PointsProvider>(
            context,
            listen: false,
          );
          pointsProv.fetchMyGrades();
        } catch (_) {}
        try {
          final enhancedProv = Provider.of<EnhancedPointsProvider>(
            context,
            listen: false,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            try {
              await enhancedProv.fetchCurrentSemester();
              if (enhancedProv.selectedSemesterId != null) {
                await enhancedProv.fetchPointsForSemester(
                  enhancedProv.selectedSemesterId!,
                );
              } else {
                await enhancedProv.fetchSemesters();
                if (enhancedProv.selectedSemesterId != null) {
                  await enhancedProv.fetchPointsForSemester(
                    enhancedProv.selectedSemesterId!,
                  );
                }
              }
            } catch (_) {}
          });
        } catch (_) {}
      });

      // Start polling after initial load
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startPolling();
      });
      _initialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.primary,
        title: const Text(
          'Trang chủ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: Builder(
          builder:
              (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
        ),
        actions: [
          Consumer<NotificationsProvider>(
            builder: (context, notif, _) {
              final count = notif.unreadCount;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: () => context.go('/student/notifications'),
                    icon: const Icon(Icons.notifications_outlined),
                  ),
                  if (count > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.red,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          count > 99 ? '99+' : count.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          Consumer<AuthProvider>(
            builder: (context, auth, _) {
              final avatar = auth.currentUser?.avatarUrl;
              final resolvedAvatar = (avatar != null && avatar.isNotEmpty)
                  ? (avatar.startsWith('http')
                      ? avatar
                      : ApiService.baseUrl.replaceAll('/api', '') +
                          (avatar.startsWith('/') ? avatar : '/$avatar'))
                  : null;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  onPressed: () => context.go('/student/profile'),
                  icon: CircleAvatar(
                    backgroundColor: Colors.white,
                    backgroundImage:
                        resolvedAvatar != null && resolvedAvatar.isNotEmpty
                            ? NetworkImage(resolvedAvatar)
                            : null,
                    child:
                        resolvedAvatar == null || resolvedAvatar.isEmpty
                            ? Text(
                              (auth.currentUser?.fullName ?? 'U')
                                  .substring(0, 1)
                                  .toUpperCase(),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                            : null,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Consumer2<AuthProvider, NotificationsProvider>(
          builder: (context, auth, notifs, _) {
            return RefreshIndicator(
              onRefresh: () async {
                final pointsProv = Provider.of<PointsProvider>(
                  context,
                  listen: false,
                );
                await Future.wait([
                  auth.checkAuthStatus(),
                  notifs.fetchAll(),
                  notifs.fetchUnread(),
                  pointsProv.fetchMyGrades(),
                ]);
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                children: [
                  _buildWelcomeSection(auth.currentUser, context),
                  const SizedBox(height: 16),
                  _buildSummaryCard(context),
                  const SizedBox(height: 20),
                  _buildFeatureGrid(context),
                  const SizedBox(height: 20),
                  _buildLatestNotificationsSection(notifs),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWelcomeSection(User? user, BuildContext context) {
    final name = user?.fullName ?? 'Sinh viên';
    final code = user?.userCode ?? 'MSSV';
    final className = 'Lớp A';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 36,
                backgroundColor: Colors.white,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'S',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.waving_hand, color: Colors.amber, size: 20),
                      const SizedBox(width: 6),
                      Text(
                        'Xin chào,',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'MSSV: $code',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          className,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    Widget _stat(String label, String value, {Color? color, IconData? icon}) =>
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color?.withOpacity(0.1) ?? Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null)
                Icon(icon, size: 24, color: color ?? Colors.grey[700]),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color ?? Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        );

    return Consumer2<PointsProvider, EnhancedPointsProvider>(
      builder: (ctx, p, enhanced, _) {
        final loading = p.isLoading || enhanced.isLoadingPoints;

        final trainingDouble =
            enhanced.pointsSummary?.totalTrainingPoints ??
            p.summary?.totalTrainingPoints ??
            0.0;
        final socialDouble =
            enhanced.pointsSummary?.totalSocialPoints ??
            p.summary?.totalSocialPoints ??
            0.0;

        final trainingText =
            loading ? '...' : trainingDouble.toStringAsFixed(0);
        final socialText = loading ? '...' : socialDouble.toStringAsFixed(1);

        // Get GPA and credits data
        final gpa = p.currentGPA;
        final gpaText = loading ? '...' : (gpa?.toStringAsFixed(2) ?? '—');
        final credits = p.totalCredits;
        final creditsText = loading ? '...' : (credits?.toString() ?? '—');

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.analytics_outlined,
                    size: 22,
                    color: Colors.grey[700],
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Thống kê học tập',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.4,
                children: [
                  _stat('GPA', gpaText, color: Colors.blue, icon: Icons.school),
                  _stat(
                    'Số tín chỉ',
                    creditsText,
                    color: Colors.green,
                    icon: Icons.book,
                  ),
                  _stat(
                    'Điểm rèn luyện',
                    trainingText,
                    color: Colors.orange,
                    icon: Icons.fitness_center,
                  ),
                  _stat(
                    'Điểm CTXH',
                    socialText,
                    color: Colors.purple,
                    icon: Icons.volunteer_activism,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFeatureGrid(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.dashboard, size: 22, color: Colors.grey[700]),
              const SizedBox(width: 8),
              Text(
                'Chức năng',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.95,
            children:
                StudentHomeScreen._features.map((f) {
                  if (f.route == '/student/meetings') {
                    return Consumer<MeetingProvider>(
                      builder: (context, meetingProv, _) {
                        if (meetingProv.meetings.isEmpty &&
                            !meetingProv.isLoading) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            meetingProv.fetchMeetings();
                          });
                        }

                        final now = DateTime.now();
                        final upcomingCount =
                            meetingProv.meetings.where((m) {
                              return m.status == 'scheduled' &&
                                  m.meetingTime.isAfter(now) &&
                                  m.meetingTime.isBefore(
                                    now.add(const Duration(hours: 24)),
                                  );
                            }).length;

                        return _buildFeatureItem(
                          context,
                          f,
                          badgeCount: upcomingCount > 0 ? upcomingCount : null,
                        );
                      },
                    );
                  }

                  return _buildFeatureItem(context, f);
                }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(
    BuildContext context,
    _FeatureItem feature, {
    int? badgeCount,
  }) {
    return InkWell(
      onTap: () => context.go(feature.route),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: feature.color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(feature.icon, size: 32, color: feature.color),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      feature.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[800],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (badgeCount != null && badgeCount > 0)
              Positioned(
                right: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.4),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 20,
                    minHeight: 20,
                  ),
                  child: Text(
                    badgeCount > 99 ? '99+' : badgeCount.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLatestNotificationsSection(NotificationsProvider prov) {
    final latest = prov.allNotifications.take(3).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.notifications_active,
                    size: 22,
                    color: Colors.grey[700],
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Thông báo mới nhất',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                ],
              ),
              if (latest.isNotEmpty)
                TextButton(
                  onPressed: () => context.go('/student/notifications'),
                  child: const Text('Xem tất cả'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child:
                latest.isEmpty
                    ? Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.notifications_none,
                              size: 48,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Không có thông báo mới',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ),
                    )
                    : Column(
                      children:
                          latest.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final n = entry.value;
                            return Column(
                              children: [
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  leading: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.notifications,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                      size: 24,
                                    ),
                                  ),
                                  title: Text(
                                    n.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    n.summary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 13,
                                    ),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        _formatDate(n.createdAt),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Icon(
                                        Icons.arrow_forward_ios,
                                        size: 14,
                                        color: Colors.grey[400],
                                      ),
                                    ],
                                  ),
                                  onTap: () => prov.markAsRead(n),
                                ),
                                if (idx < latest.length - 1)
                                  Divider(height: 1, indent: 72, endIndent: 16),
                              ],
                            );
                          }).toList(),
                    ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    if (now.difference(dt).inDays == 0) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

class _FeatureItem {
  final String label;
  final IconData icon;
  final String route;
  final Color color;

  const _FeatureItem(this.label, this.icon, this.route, this.color);
}
