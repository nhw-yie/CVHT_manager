import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

class AdvisorPointFeedbacksScreen extends StatefulWidget {
  const AdvisorPointFeedbacksScreen({super.key});

  @override
  State<AdvisorPointFeedbacksScreen> createState() =>
      _AdvisorPointFeedbacksScreenState();
}

class _AdvisorPointFeedbacksScreenState
    extends State<AdvisorPointFeedbacksScreen> {
  final ApiService _api = ApiService.instance;
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _feedbacks = [];

  @override
  void initState() {
    super.initState();
    _loadFeedbacks();
  }

  Future<void> _loadFeedbacks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final resp = await _api.getPointFeedbacks();
      final data = resp['data'] ?? resp;

      List<Map<String, dynamic>> list = [];
      if (data is List) {
        list = data.cast<Map<String, dynamic>>();
      } else if (data is Map && data['data'] is List) {
        list = (data['data'] as List).cast<Map<String, dynamic>>();
      }

      setState(() => _feedbacks = list);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Đang chờ';
      case 'approved':
        return 'Đã xử lý';
      case 'rejected':
        return 'Từ chối';
      default:
        return status;
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange.shade700;
      case 'approved':
        return Colors.green.shade700;
      case 'rejected':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade600;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.pending_actions;
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      default:
        return Icons.help_outline;
    }
  }

  // Kiểm tra đã thực sự xử lý chưa (có phản hồi từ cố vấn)
  bool _isActuallyProcessed(Map<String, dynamic> item) {
    final status = (item['status'] ?? '').toString().toLowerCase();
    final hasResponse =
        (item['advisor_response'] ?? item['advisorResponse']) != null;
    return status == 'approved' || status == 'rejected' || hasResponse;
  }

  Future<String> _getStudentClass(int? studentId) async {
    if (studentId == null) return '-';
    // Bạn có thể cache nếu cần, tạm bỏ để đơn giản
    try {
      final studentResp = await _api.getStudentById(studentId);
      final student = studentResp['data'] ?? studentResp;
      final classId = student['class_id'] ?? student['classId'];
      if (classId == null) return '-';

      final classResp = await _api.getClassDetail(
        classId is int ? classId : int.parse(classId.toString()),
      );
      final classData = classResp['data'] ?? classResp;
      return classData['class_name'] ?? classData['name'] ?? 'Lớp $classId';
    } catch (_) {
      return '-';
    }
  }

  Future<void> _respondToFeedback(int feedbackId) async {
    final TextEditingController controller = TextEditingController();
    String? action = 'approved';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Phản hồi khiếu nại'),
            content: StatefulBuilder(
              builder:
                  (context, setStateDialog) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        value: action,
                        decoration: const InputDecoration(
                          labelText: 'Chọn hành động',
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'approved',
                            child: Row(
                              children: const [
                                Icon(Icons.check, color: Colors.green),
                                SizedBox(width: 8),
                                Text('Chấp nhận'),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'rejected',
                            child: Row(
                              children: const [
                                Icon(Icons.close, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Từ chối'),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (v) => setStateDialog(() => action = v),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: controller,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Nội dung phản hồi',
                          hintText: 'Nhập ít nhất 10 ký tự...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.trim().length < 10) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Phải nhập ít nhất 10 ký tự'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Gửi'),
              ),
            ],
          ),
    );

    if (!confirmed!) return;

    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.respondToPointFeedback(
        feedbackId: feedbackId,
        status: action!,
        advisorResponse: controller.text.trim(),
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Đã gửi phản hồi thành công'),
          backgroundColor: Colors.green,
        ),
      );
      _loadFeedbacks();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingCount =
        _feedbacks
            .where(
              (e) => (e['status'] ?? '').toString().toLowerCase() == 'pending',
            )
            .length;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Phản hồi điểm',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions:
            pendingCount > 0
                ? [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$pendingCount chờ xử lý',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ]
                : null,
      ),
      body: RefreshIndicator(
        onRefresh: _loadFeedbacks,
        child:
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? _buildErrorWidget()
                : _feedbacks.isEmpty
                ? _buildEmptyWidget()
                : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _feedbacks.length,
                  itemBuilder: (context, index) {
                    final item = _feedbacks[index];
                    final id = item['id'] ?? item['feedback_id'] ?? index + 1;
                    final status = (item['status'] ?? 'pending').toString();
                    final createdAt =
                        DateTime.tryParse(
                          item['created_at']?.toString() ?? '',
                        ) ??
                        DateTime.now();
                    final studentName =
                        (item['student_name'] ??
                                item['student']?['full_name'] ??
                                '-')
                            .toString();
                    final mssv =
                        (item['user_code'] ??
                                item['student_code'] ??
                                item['mssv'] ??
                                '-')
                            .toString();
                    final content = (item['feedback_content'] ?? '').toString();
                    final advisorResponse =
                        item['advisor_response'] ?? item['advisorResponse'];

                    final isProcessed = _isActuallyProcessed(item);

                    return Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ExpansionTile(
                        leading: CircleAvatar(
                          backgroundColor: _getStatusColor(
                            status,
                          ).withOpacity(0.1),
                          child: Icon(
                            _getStatusIcon(status),
                            color: _getStatusColor(status),
                          ),
                        ),
                        title: Text(
                          'Phản hồi #$id',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$studentName • MSSV: $mssv'),
                            Row(
                              children: [
                                Icon(
                                  Icons.access_time,
                                  size: 14,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  DateFormat(
                                    'dd/MM/yyyy HH:mm',
                                  ).format(createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(
                                      status,
                                    ).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _getStatusText(status),
                                    style: TextStyle(
                                      color: _getStatusColor(status),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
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
                                  'Nội dung khiếu nại:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  content,
                                  style: const TextStyle(height: 1.5),
                                ),
                                if (advisorResponse != null) ...[
                                  const SizedBox(height: 16),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Phản hồi của bạn:',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blue,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(advisorResponse.toString()),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    if (!isProcessed)
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed:
                                              () => _respondToFeedback(
                                                id is int
                                                    ? id
                                                    : int.tryParse(
                                                          id.toString(),
                                                        ) ??
                                                        0,
                                              ),
                                          icon: const Icon(Icons.reply),
                                          label: const Text('Phản hồi ngay'),
                                        ),
                                      ),
                                    if (!isProcessed) const SizedBox(width: 12),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _loadFeedbacks,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Làm mới'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loadFeedbacks,
        icon: const Icon(Icons.refresh),
        label: const Text('Làm mới'),
      ),
    );
  }

  Widget _buildErrorWidget() => Center(child: Text('Lỗi: $_error'));

  Widget _buildEmptyWidget() => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.inbox, size: 80, color: Colors.grey[400]),
        const SizedBox(height: 16),
        const Text(
          'Chưa có phản hồi nào',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text('Khi sinh viên gửi khiếu nại điểm, sẽ hiển thị ở đây'),
      ],
    ),
  );
}
