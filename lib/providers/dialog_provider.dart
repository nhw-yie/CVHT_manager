// lib/providers/dialog_provider.dart

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';
import '../services/websocket_service.dart';
import '../models/conversation.dart';
import '../models/dialog_message.dart';
import '../utils/error_handler.dart';

/// Provider for Dialog/Messaging functionality
/// Works for both Student and Advisor roles
class DialogProvider extends ChangeNotifier {
  final ApiService _api = ApiService.instance;
  final WebSocketService _ws = WebSocketService();

  // Stream subscriptions
  StreamSubscription? _messageSubscription;
  StreamSubscription? _typingSubscription;
  StreamSubscription? _messageReadSubscription;
  StreamSubscription? _connectionSubscription;

  // Conversations list
  List<Conversation> _conversations = [];
  List<Conversation> get conversations => List.unmodifiable(_conversations);

  // Current conversation
  Conversation? _currentConversation;
  Conversation? get currentConversation => _currentConversation;

  // Messages in current conversation
  List<DialogMessage> _messages = [];
  List<DialogMessage> get messages => List.unmodifiable(_messages);

  // Current user info
  int? _currentUserId;
  String? _currentUserRole; // 'student' or 'advisor'

  // Unread count (for badge)
  int _unreadCount = 0;
  int get unreadCount => _unreadCount;

  // Loading states
  bool _isLoadingConversations = false;
  bool get isLoadingConversations => _isLoadingConversations;

  bool _isLoadingMessages = false;
  bool get isLoadingMessages => _isLoadingMessages;

  bool _isSending = false;
  bool get isSending => _isSending;

  String? _error;
  String? get error => _error;

  // Partner typing status
  bool _partnerIsTyping = false;
  bool get partnerIsTyping => _partnerIsTyping;

  // Current partner ID for WebSocket subscription
  int? _currentPartnerId;

  // Typing timer
  Timer? _typingTimer;

  DialogProvider() {
    _initializeWebSocket();
    _fetchCurrentUserInfo();
  }

  /// Fetch current user info (ID and role)
  Future<void> _fetchCurrentUserInfo() async {
    try {
      final userInfo = await _api.me();
      final data = userInfo['data'] ?? userInfo;
      _currentUserId = data['id'] ?? data['user_id'];
      _currentUserRole = data['role']?.toString().toLowerCase();

      debugPrint('📋 Current user: ID=$_currentUserId, Role=$_currentUserRole');

      // Initialize WebSocket with user info
      if (_currentUserId != null && _currentUserRole != null) {
        final token = await _api.getWebSocketAuthToken();
        await _ws.initialize(
          userId: _currentUserId.toString(),
          userRole: _currentUserRole!,
          jwtToken: token ?? '',
        );
      }
    } catch (e) {
      debugPrint('❌ Failed to fetch current user info: $e');
    }
  }

  /// Initialize WebSocket connection and listeners
  void _initializeWebSocket() {
    debugPrint('🔧 Initializing WebSocket listeners...');

    // Listen for new messages
    _messageSubscription = _ws.onMessage.listen((data) {
      debugPrint('📨 New message received via WebSocket: $data');
      _handleNewMessage(data);
    });

    // Listen for typing events
    _typingSubscription = _ws.onTyping.listen((data) {
      debugPrint('⌨️ Typing event received via WebSocket: $data');
      _handleTypingEvent(data);
    });

    // Listen for message read events
    _messageReadSubscription = _ws.onMessageRead.listen((data) {
      debugPrint('📖 Message read event received via WebSocket: $data');
      _handleMessageReadEvent(data);
    });

    // Listen for connection changes
    _connectionSubscription = _ws.onConnectionChange.listen((isConnected) {
      debugPrint('🔌 WebSocket connection changed: $isConnected');
      if (isConnected && _currentConversation != null) {
        // Subscribe to partner's channel when connection is established
        _ws.subscribeToPartner(_currentConversation!.partnerId);
      }
    });
  }

  /// Handle new message from WebSocket
  void _handleNewMessage(Map<String, dynamic> data) {
    try {
      final messageData = data['message'] ?? data;
      final message = DialogMessage.fromJson(messageData);

      // Determine if this message belongs to current conversation
      final isForCurrentConversation =
          _currentPartnerId != null &&
          _isMessageForPartner(message, _currentPartnerId!);

      // Add message to list if it's for current conversation
      if (isForCurrentConversation) {
        // Check for duplicates before adding
        final isDuplicate = _messages.any(
          (m) => m.messageId == message.messageId,
        );
        if (!isDuplicate) {
          _messages.add(message);
          // Sort messages by time
          _messages.sort((a, b) => a.sentAt.compareTo(b.sentAt));

          // Auto-mark as read if message is from partner and we're in the conversation
          if (!_isMessageFromCurrentUser(message)) {
            _markMessageAsRead(message.messageId);
          }
        }
      }

      // Update conversation list
      _updateConversationFromMessage(message, isForCurrentConversation);

      // Update unread count only if message is not for current conversation
      if (!isForCurrentConversation && !_isMessageFromCurrentUser(message)) {
        fetchUnreadCount();
      }

      notifyListeners();
    } catch (e) {
      if (kDebugMode) debugPrint('Error handling new message: $e');
    }
  }

  /// Check if message is from current user
  bool _isMessageFromCurrentUser(DialogMessage message) {
    if (_currentUserId == null || _currentUserRole == null) return false;

    if (_currentUserRole == 'student') {
      return message.senderType == 'student';
    } else {
      return message.senderType == 'advisor';
    }
  }

  /// Check if message belongs to conversation with partnerId
  bool _isMessageForPartner(DialogMessage message, int partnerId) {
    if (_currentUserId == null || _currentUserRole == null) return false;

    // For student: check if message is between student and this advisor
    if (_currentUserRole == 'student') {
      return (message.senderId == _currentUserId &&
              message.receiverId == partnerId) ||
          (message.senderId == partnerId &&
              message.receiverId == _currentUserId);
    }
    // For advisor: check if message is between advisor and this student
    else {
      return (message.senderId == _currentUserId &&
              message.receiverId == partnerId) ||
          (message.senderId == partnerId &&
              message.receiverId == _currentUserId);
    }
  }

  /// Get partner ID from message based on current user
  int _getPartnerIdFromMessage(DialogMessage message) {
    if (_currentUserId == null) return 0;

    if (message.senderId == _currentUserId) {
      return message.receiverId;
    } else {
      return message.senderId;
    }
  }

  /// Mark message as read
  Future<void> _markMessageAsRead(int messageId) async {
    try {
      await _api.markMessageAsRead(messageId);
    } catch (e) {
      if (kDebugMode) debugPrint('Failed to mark message as read: $e');
    }
  }

  /// Handle typing event from WebSocket
  void _handleTypingEvent(Map<String, dynamic> data) {
    try {
      final partnerId = data['user_id'] ?? data['partner_id'];
      final isTyping = data['is_typing'] ?? false;

      // Only update if it's the current conversation partner
      if (partnerId != null && partnerId == _currentPartnerId) {
        _partnerIsTyping = isTyping;
        notifyListeners();

        // Clear typing after 5 seconds if no update
        if (isTyping) {
          _typingTimer?.cancel();
          _typingTimer = Timer(const Duration(seconds: 5), () {
            _partnerIsTyping = false;
            notifyListeners();
          });
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error handling typing event: $e');
    }
  }

  /// Handle message read event from WebSocket
  void _handleMessageReadEvent(Map<String, dynamic> data) {
    try {
      final messageId = data['message_id'];

      // Update message status in list
      final index = _messages.indexWhere((m) => m.messageId == messageId);
      if (index != -1) {
        _messages[index] = _messages[index].copyWith(isRead: true);
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error handling message read event: $e');
    }
  }

  /// Update conversation from new message
  void _updateConversationFromMessage(
    DialogMessage message,
    bool isCurrentConversation,
  ) {
    if (_currentUserId == null || _currentUserRole == null) return;

    // Determine the partner ID (the other person in the conversation)
    final partnerId = _getPartnerIdFromMessage(message);

    final index = _conversations.indexWhere((c) => c.partnerId == partnerId);
    if (index != -1) {
      final conv = _conversations[index];

      // Only increment unread count if:
      // 1. Message is from partner (not from current user)
      // 2. This is not the current open conversation
      final isSentByMe = _isMessageFromCurrentUser(message);
      final shouldIncrementUnread = !isSentByMe && !isCurrentConversation;

      _conversations[index] = Conversation(
        conversationId: conv.conversationId,
        partnerId: conv.partnerId,
        partnerName: conv.partnerName,
        partnerAvatar: conv.partnerAvatar,
        partnerType: conv.partnerType,
        partnerCode: conv.partnerCode,
        className: conv.className,
        lastMessage: message.content,
        lastMessageTime: message.sentAt,
        unreadCount:
            shouldIncrementUnread ? conv.unreadCount + 1 : conv.unreadCount,
      );

      // Move this conversation to top of list
      final updatedConv = _conversations.removeAt(index);
      _conversations.insert(0, updatedConv);
    }
  }

  /// Fetch conversations list
  Future<void> fetchConversations() async {
    if (_isLoadingConversations) return;

    _isLoadingConversations = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _api.getConversations();
      final List<dynamic> conversationList = response['data'] ?? [];

      _conversations =
          conversationList.map((item) => Conversation.fromJson(item)).toList();

      // Sort conversations by last message time
      _conversations.sort(
        (a, b) => (b.lastMessageTime ?? DateTime(0)).compareTo(
          a.lastMessageTime ?? DateTime(0),
        ),
      );

      // Fetch overall unread count
      await fetchUnreadCount();
    } catch (e) {
      _error = ErrorHandler.getDisplayMessage(e);
      if (kDebugMode) debugPrint('Error fetching conversations: $e');
    } finally {
      _isLoadingConversations = false;
      notifyListeners();
    }
  }

  /// Select a conversation and load its messages
  Future<void> selectConversation(Conversation conversation) async {
    try {
      if (_currentConversation?.partnerId == conversation.partnerId) {
        // Same conversation, just return
        return;
      }

      // Unsubscribe from previous conversation
      if (_currentPartnerId != null) {
        _ws.unsubscribeFromPartner(_currentPartnerId!);
        _partnerIsTyping = false;
      }

      _currentConversation = conversation;
      _currentPartnerId = conversation.partnerId;
      _messages.clear();

      notifyListeners();

      // Subscribe to the new conversation's channel
      await _ws.subscribeToPartner(conversation.partnerId);

      // Load messages for this conversation
      await fetchMessages();

      // Mark conversation as read locally
      _markConversationAsRead(conversation.partnerId);
    } catch (e) {
      _error = ErrorHandler.getDisplayMessage(e);
      debugPrint('❌ Error selecting conversation: $e');
      notifyListeners();
    }
  }

  /// Load messages for current conversation
  Future<void> fetchMessages() async {
    if (_currentConversation == null) return;
    if (_isLoadingMessages) return;

    _isLoadingMessages = true;
    _error = null;
    notifyListeners();

    try {
      // Use the correct API endpoint: GET /dialogs/messages?partner_id={id}
      final response = await _api.getDialogMessages(
        _currentConversation!.partnerId,
      );
      final List<dynamic> messagesList = response['data'] ?? [];

      _messages =
          messagesList.map((item) => DialogMessage.fromJson(item)).toList();

      // Sort messages by time
      _messages.sort((a, b) => a.sentAt.compareTo(b.sentAt));

      // Mark all messages from partner as read
      _markAllMessagesAsRead();
    } catch (e) {
      _error = ErrorHandler.getDisplayMessage(e);
      if (kDebugMode) debugPrint('Error fetching messages: $e');
    } finally {
      _isLoadingMessages = false;
      notifyListeners();
    }
  }

  /// Send a new message
  Future<bool> sendMessage({
    required int partnerId,
    required String content,
    File? attachment,
    PlatformFile? platformFile,
  }) async {
    debugPrint('📤 DialogProvider: Sending message to partner $partnerId');
    debugPrint('📤 DialogProvider: Content: ${content.isEmpty ? "(empty)" : content.substring(0, content.length > 50 ? 50 : content.length)}');
    debugPrint('📤 DialogProvider: Attachment (File): ${attachment != null ? attachment.path : "null"}');
    debugPrint('📤 DialogProvider: Attachment (PlatformFile): ${platformFile != null ? platformFile.name : "null"}');

    // Content can be empty if there's an attachment
    if (content.trim().isEmpty && attachment == null && platformFile == null) {
      debugPrint('❌ DialogProvider: Both content and attachment are empty');
      _error = 'Nội dung tin nhắn hoặc file đính kèm không được để trống';
      notifyListeners();
      return false;
    }

    // Validate file size (max 10MB as per API doc)
    if (attachment != null) {
      try {
        final fileSize = await attachment.length();
        debugPrint('📤 DialogProvider: File size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
        const maxSize = 10 * 1024 * 1024; // 10MB
        if (fileSize > maxSize) {
          debugPrint('❌ DialogProvider: File size exceeds limit (${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB > 10 MB)');
          _error = 'File đính kèm không được vượt quá 10MB';
          notifyListeners();
          return false;
        }
      } catch (e) {
        debugPrint('❌ DialogProvider: Error getting file size: $e');
        _error = 'Không thể đọc kích thước file';
        notifyListeners();
        return false;
      }
    } else if (platformFile != null) {
      final fileSize = platformFile.size;
      debugPrint('📤 DialogProvider: PlatformFile size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
      const maxSize = 10 * 1024 * 1024; // 10MB
      if (fileSize > maxSize) {
        debugPrint('❌ DialogProvider: File size exceeds limit (${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB > 10 MB)');
        _error = 'File đính kèm không được vượt quá 10MB';
        notifyListeners();
        return false;
      }
    }

    _isSending = true;
    _error = null;
    notifyListeners();

    // Stop typing indicator
    if (_currentConversation != null) {
      _ws.emitTyping(partnerId, false);
    }

    try {
      debugPrint('📤 DialogProvider: Calling API to send message...');
      final resp = await _api.sendDialogMessage(
        partnerId: partnerId,
        content: content,
        attachment: attachment,
        platformFile: platformFile,
      );
      debugPrint('📤 DialogProvider: API response received');

      final data = resp['data'] ?? resp;
      if (data is Map<String, dynamic>) {
        final newMsg = DialogMessage.fromJson(data);

        // Add message immediately for better UX (optimistic update)
        final isDuplicate = _messages.any(
          (m) => m.messageId == newMsg.messageId,
        );
        if (!isDuplicate) {
          _messages.add(newMsg);
          // Sort messages by time
          _messages.sort((a, b) => a.sentAt.compareTo(b.sentAt));
        }

        // Update conversation list with new message
        _updateConversationFromMessage(newMsg, true);

        debugPrint('✅ DialogProvider: Message sent successfully. Message ID: ${newMsg.messageId}');
        if (newMsg.hasAttachment) {
          debugPrint('📎 DialogProvider: Message has attachment: ${newMsg.attachmentName ?? newMsg.attachmentPath}');
        }

        notifyListeners();
        return true;
      }
      debugPrint('⚠️ DialogProvider: Invalid response format from API');
      return false;
    } catch (e, stackTrace) {
      _error = _extractError(e);
      debugPrint('❌ DialogProvider.sendMessage error: $e');
      debugPrint('❌ DialogProvider.sendMessage stack trace: $stackTrace');
      notifyListeners();
      return false;
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  /// Mark conversation as read locally
  void _markConversationAsRead(int partnerId) {
    final index = _conversations.indexWhere((c) => c.partnerId == partnerId);
    if (index != -1) {
      _conversations[index] = Conversation(
        conversationId: _conversations[index].conversationId,
        partnerId: _conversations[index].partnerId,
        partnerName: _conversations[index].partnerName,
        partnerAvatar: _conversations[index].partnerAvatar,
        partnerType: _conversations[index].partnerType,
        partnerCode: _conversations[index].partnerCode,
        className: _conversations[index].className,
        lastMessage: _conversations[index].lastMessage,
        lastMessageTime: _conversations[index].lastMessageTime,
        unreadCount: 0,
      );
    }
  }

  /// Mark all messages in current conversation as read
  Future<void> _markAllMessagesAsRead() async {
    if (_currentConversation == null) return;

    try {
      // Find unread messages from partner and mark them as read
      final unreadMessages =
          _messages
              .where((m) => !_isMessageFromCurrentUser(m) && m.messageId != 0)
              .toList();

      for (final message in unreadMessages) {
        await _markMessageAsRead(message.messageId);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error marking messages as read: $e');
    }
  }

  /// Fetch unread message count
  Future<void> fetchUnreadCount() async {
    try {
      final response = await _api.get('dialogs/unread-count');
      _unreadCount = response['data'] ?? 0;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) debugPrint('Error fetching unread count: $e');
    }
  }

  /// Refresh conversations
  Future<void> refreshConversations() async {
    await fetchConversations();
  }

  /// Search conversations
  List<Conversation> searchConversations(String query) {
    if (query.trim().isEmpty) return conversations;

    final lowerQuery = query.toLowerCase();
    return _conversations
        .where(
          (conv) =>
              conv.partnerName.toLowerCase().contains(lowerQuery) ||
              (conv.partnerCode?.toLowerCase().contains(lowerQuery) ?? false) ||
              (conv.className?.toLowerCase().contains(lowerQuery) ?? false),
        )
        .toList();
  }

  /// Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Reset state
  /// Emit typing indicator
  void setTyping(bool isTyping) {
    if (_currentPartnerId != null) {
      debugPrint(
        '⌨️ Setting typing status: $isTyping for partner $_currentPartnerId',
      );
      _ws.emitTyping(_currentPartnerId!, isTyping);
    }
  }

  /// Delete a message (only sender can delete)
  Future<bool> deleteMessage(int messageId) async {
    try {
      await _api.deleteDialogMessage(messageId);
      _messages.removeWhere((m) => m.messageId == messageId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _extractError(e);
      if (kDebugMode) debugPrint('DialogProvider.deleteMessage error: $e');
      notifyListeners();
      return false;
    }
  }

  void reset() {
    _conversations.clear();
    _messages.clear();
    _currentConversation = null;
    _currentPartnerId = null;
    _unreadCount = 0;
    _partnerIsTyping = false;
    _error = null;
    _isLoadingConversations = false;
    _isLoadingMessages = false;
    _isSending = false;
    notifyListeners();
  }

  /// Search messages in current conversation
  Future<List<DialogMessage>> searchMessages({
    required int partnerId,
    required String keyword,
  }) async {
    if (keyword.trim().isEmpty) return [];

    try {
      final resp = await _api.searchDialogMessages(
        partnerId: partnerId,
        keyword: keyword,
      );
      final data = resp['data'] ?? resp;

      if (data is List) {
        return data
            .map((e) => DialogMessage.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      if (kDebugMode) debugPrint('DialogProvider.searchMessages error: $e');
      return [];
    }
  }

  String _extractError(Object e) {
    try {
      return ErrorHandler.mapToMessage(e);
    } catch (_) {
      return e.toString();
    }
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _typingSubscription?.cancel();
    _messageReadSubscription?.cancel();
    _connectionSubscription?.cancel();
    _typingTimer?.cancel();

    if (_currentPartnerId != null) {
      _ws.unsubscribeFromPartner(_currentPartnerId!);
    }

    _ws.disconnect();
    super.dispose();
  }
}
