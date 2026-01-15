import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../services/grades_api_extensions.dart';
import '../utils/error_handler.dart';

/// Provider to manage point feedback (phản hồi điểm rèn luyện/CTXH) for students.
class PointFeedbackProvider extends ChangeNotifier {
  /// Raw feedbacks returned from the API.
  List<Map<String, dynamic>> feedbacks = [];

  /// Currently selected feedback detail.
  Map<String, dynamic>? selectedFeedback;

  /// Loading and error state for the provider.
  bool isLoading = false;
  String? errorMessage;

  /// Status filter for client-side filtering. Values: all/pending/approved/rejected
  String statusFilter = 'all';

  /// Currently loaded student id (if any)
  int? currentStudentId;

  /// Fetch a list of point feedbacks.
  Future<void> fetchFeedbacks({
    int? studentId,
    int? semesterId,
    String? status,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final api = ApiService.instance;
      final resp = await api.getPointFeedbacks(
        semesterId: semesterId,
        status: status,
      );

      if (resp['success'] == true) {
        feedbacks = List<Map<String, dynamic>>.from(resp['data'] ?? []);
        currentStudentId = studentId;
      } else {
        errorMessage = resp['message'] ?? 'Error fetching feedbacks';
      }
    } catch (e) {
      errorMessage = ErrorHandler.mapToMessage(e);
      if (kDebugMode) print('PointFeedbackProvider.fetchFeedbacks error: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Get feedback detail by ID
  Future<void> fetchFeedbackDetail(int feedbackId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final api = ApiService.instance;
      final resp = await api.getPointFeedbackById(feedbackId);

      if (resp['success'] == true) {
        selectedFeedback = resp['data'] as Map<String, dynamic>?;
      } else {
        errorMessage = resp['message'] ?? 'Error fetching feedback detail';
      }
    } catch (e) {
      errorMessage = ErrorHandler.mapToMessage(e);
      if (kDebugMode)
        print('PointFeedbackProvider.fetchFeedbackDetail error: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Respond to feedback (advisor only)
  Future<bool> respondToFeedback({
    required int feedbackId,
    required String status, // "approved" or "rejected"
    required String advisorResponse,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final api = ApiService.instance;
      final resp = await api.respondToPointFeedback(
        feedbackId: feedbackId,
        status: status,
        advisorResponse: advisorResponse,
      );

      if (resp['success'] == true) {
        // Refresh feedbacks list
        if (currentStudentId != null) {
          await fetchFeedbacks(studentId: currentStudentId);
        }
        return true;
      } else {
        errorMessage = resp['message'] ?? 'Error responding to feedback';
        return false;
      }
    } catch (e) {
      errorMessage = ErrorHandler.mapToMessage(e);
      if (kDebugMode)
        print('PointFeedbackProvider.respondToFeedback error: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Apply status filter
  void setStatusFilter(String filter) {
    statusFilter = filter;
    notifyListeners();
  }

  /// Get filtered feedbacks based on current status filter
  List<Map<String, dynamic>> get filteredFeedbacks {
    if (statusFilter == 'all') return feedbacks;
    return feedbacks.where((f) => f['status'] == statusFilter).toList();
  }

  /// Clear all data
  void clear() {
    feedbacks.clear();
    selectedFeedback = null;
    errorMessage = null;
    currentStudentId = null;
    notifyListeners();
  }
}
