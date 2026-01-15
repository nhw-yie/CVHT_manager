import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:dio/dio.dart';
import 'api_service.dart';
import '../config/env_config.dart';

/// WebSocket service for real-time messaging with Laravel Reverb
/// Implements Pusher protocol for WebSocket communication
class WebSocketService {
  static final WebSocketService _instance = WebSocketService._internal();
  factory WebSocketService() => _instance;
  static WebSocketService get instance => _instance;
  WebSocketService._internal();

  // WebSocket endpoints and app key are now loaded from .env via EnvConfig

  WebSocketChannel? _channel;
  bool _isConnected = false;
  String? _socketId;
  Timer? _pingTimer;
  Timer? _reconnectTimer;

  // User info
  String? _userId;
  String? _userRole;
  String? _jwtToken;

  // Track subscribed channels
  final Set<String> _subscribedChannels = {};

  // Stream controllers for events
  final StreamController<Map<String, dynamic>> _messageController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _typingController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _messageReadController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  // Public streams
  Stream<Map<String, dynamic>> get onMessage => _messageController.stream;
  Stream<Map<String, dynamic>> get onTyping => _typingController.stream;
  Stream<Map<String, dynamic>> get onMessageRead =>
      _messageReadController.stream;
  Stream<bool> get onConnectionChange => _connectionController.stream;

  bool get isConnected => _isConnected;
  String? get userId => _userId;
  String? get userRole => _userRole;
  String? get socketId => _socketId;

  /// Initialize WebSocket service with user credentials
  Future<void> initialize({
    required String userId,
    required String userRole,
    required String jwtToken,
  }) async {
    _userId = userId;
    _userRole = userRole;
    _jwtToken = jwtToken;

    debugPrint(
      '🔧 WebSocketService initialized for user: $userId (role: $userRole)',
    );

    await connect();
  }

  /// Connect to Reverb WebSocket server
  Future<void> connect() async {
    if (_isConnected) {
      debugPrint('🔌 WebSocket already connected');
      return;
    }

    if (_jwtToken == null || _userId == null || _userRole == null) {
      debugPrint(
        '❌ WebSocket: Missing credentials (token, userId, or userRole)',
      );
      return;
    }

    try {
      // Choose URL based on platform using EnvConfig
      String baseUrl = EnvConfig.websocketUrl;
      String appKey = EnvConfig.websocketAppKey;

      // Ensure baseUrl doesn't have trailing slash and handle potential port issues
      baseUrl = baseUrl.replaceAll(RegExp(r'/$'), '');

      // Remove any duplicate ports (common issue in configuration)
      final uri = Uri.parse(baseUrl);
      String cleanBaseUrl;

      if (uri.hasPort && uri.port > 0) {
        cleanBaseUrl = '${uri.scheme}://${uri.host}:${uri.port}';
      } else {
        cleanBaseUrl = '${uri.scheme}://${uri.host}';
      }

      final wsUrl =
          '$cleanBaseUrl/app/$appKey?protocol=7&client=js&version=7.0.0';
      debugPrint('🚀 Connecting to WebSocket: $wsUrl');

      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

      // Listen to WebSocket stream
      _channel!.stream.listen(
        (message) => _handleMessage(message),
        onError: _handleError,
        onDone: _handleDisconnect,
      );

      // Start ping timer to keep connection alive
      _startPingTimer();

      debugPrint('✅ WebSocket connection established');
    } catch (e) {
      debugPrint('❌ WebSocket connection error: $e');
      _isConnected = false;
      _connectionController.add(false);
      _scheduleReconnect();
    }
  }

  /// Handle incoming WebSocket messages
  void _handleMessage(dynamic message) {
    try {
      final data = jsonDecode(message as String);
      debugPrint('📨 WebSocket message received: $data');

      final event = data['event'] as String?;

      switch (event) {
        case 'pusher:connection_established':
          final connectionData = jsonDecode(data['data'] ?? '{}');
          _socketId = connectionData['socket_id'];
          _isConnected = true;
          _connectionController.add(true);
          debugPrint('🔗 WebSocket connected with socket ID: $_socketId');
          break;

        case 'pusher:error':
          debugPrint('⚠️ WebSocket error: ${data['data']}');
          _handleError(data['data']);
          break;

        case 'message.sent':
          final messageData =
              data['data'] is String
                  ? jsonDecode(data['data'])
                  : data['data'] ?? {};
          _messageController.add(messageData);
          break;

        case 'user.typing':
          final typingData =
              data['data'] is String
                  ? jsonDecode(data['data'])
                  : data['data'] ?? {};
          _typingController.add(typingData);
          break;

        case 'message.read':
          final readData =
              data['data'] is String
                  ? jsonDecode(data['data'])
                  : data['data'] ?? {};
          _messageReadController.add(readData);
          break;

        case 'pusher:pong':
          debugPrint('🏓 WebSocket pong received');
          break;

        default:
          debugPrint('🔍 Unhandled WebSocket event: $event');
      }
    } catch (e) {
      debugPrint('❌ Error handling WebSocket message: $e');
    }
  }

  /// Handle WebSocket errors
  void _handleError(dynamic error) {
    debugPrint('❌ WebSocket error: $error');
    _isConnected = false;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  /// Handle WebSocket disconnection
  void _handleDisconnect() {
    debugPrint('🔌 WebSocket disconnected');
    _isConnected = false;
    _socketId = null;
    _connectionController.add(false);
    _scheduleReconnect();
  }

  /// Start ping timer to keep connection alive
  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_isConnected && _channel != null) {
        _sendPing();
      }
    });
  }

  /// Send ping to keep connection alive
  void _sendPing() {
    if (_isConnected && _channel != null) {
      final pingMessage = jsonEncode({'event': 'pusher:ping', 'data': {}});
      _channel!.sink.add(pingMessage);
      debugPrint('🏓 WebSocket ping sent');
    }
  }

  /// Schedule reconnection after delay
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () {
      if (!_isConnected) {
        debugPrint('🔄 Attempting to reconnect WebSocket...');
        connect();
      }
    });
  }

  /// Disconnect from WebSocket
  Future<void> disconnect() async {
    try {
      _pingTimer?.cancel();
      _reconnectTimer?.cancel();
      _subscribedChannels.clear();

      if (_channel != null) {
        await _channel!.sink.close(status.goingAway);
        _channel = null;
      }

      _isConnected = false;
      _socketId = null;
      _connectionController.add(false);

      debugPrint('👋 WebSocket disconnected successfully');
    } catch (e) {
      debugPrint('❌ Error disconnecting WebSocket: $e');
    }
  }

  /// Subscribe to a channel
  void subscribeToChannel(String channelName) {
    if (!_isConnected || _channel == null) {
      debugPrint('⚠️ Cannot subscribe to channel: WebSocket not connected');
      return;
    }

    final subscribeMessage = jsonEncode({
      'event': 'pusher:subscribe',
      'data': {'channel': channelName},
    });

    _channel!.sink.add(subscribeMessage);
    _subscribedChannels.add(channelName);

    debugPrint('📡 Subscribed to channel: $channelName');
  }

  /// Subscribe to private channel (requires authentication)
  Future<void> subscribeToPrivateChannel(String channelName) async {
    if (!_isConnected || _channel == null || _socketId == null) {
      debugPrint('⚠️ Cannot subscribe to private channel: WebSocket not ready');
      return;
    }

    try {
      // Get channel authentication from Laravel backend
      final authData = await _getChannelAuth(channelName);

      final subscribeMessage = jsonEncode({
        'event': 'pusher:subscribe',
        'data': {'channel': channelName, 'auth': authData['auth']},
      });

      _channel!.sink.add(subscribeMessage);
      _subscribedChannels.add(channelName);

      debugPrint('🔐 Subscribed to private channel: $channelName');
    } catch (e) {
      debugPrint('❌ Error subscribing to private channel $channelName: $e');
    }
  }

  /// Get channel authentication from Laravel backend
  Future<Map<String, dynamic>> _getChannelAuth(String channelName) async {
    final token = await ApiService.instance.getWebSocketAuthToken();

    final response = await ApiService.instance.dio.post(
      '/broadcasting/auth',
      data: {'socket_id': _socketId, 'channel_name': channelName},
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ),
    );

    return response.data;
  }

  /// Subscribe to partner's channel (for chat)
  Future<void> subscribeToPartner(int partnerId) async {
    if (_userId == null || _userRole == null) {
      debugPrint('⚠️ Cannot subscribe: Missing user info');
      return;
    }

    // Determine channel name based on current user role
    String channelName;
    if (_userRole == 'student') {
      // Student subscribes to their own channel to receive messages from advisor
      channelName = 'private-chat.student.$_userId';
    } else {
      // Advisor subscribes to their own channel to receive messages from students
      channelName = 'private-chat.advisor.$_userId';
    }

    await subscribeToPrivateChannel(channelName);
  }

  /// Unsubscribe from partner's channel
  void unsubscribeFromPartner(int partnerId) {
    if (_userId == null || _userRole == null) return;

    String channelName;
    if (_userRole == 'student') {
      channelName = 'private-chat.student.$_userId';
    } else {
      channelName = 'private-chat.advisor.$_userId';
    }

    if (_subscribedChannels.contains(channelName)) {
      final unsubscribeMessage = jsonEncode({
        'event': 'pusher:unsubscribe',
        'data': {'channel': channelName},
      });

      if (_isConnected && _channel != null) {
        _channel!.sink.add(unsubscribeMessage);
      }

      _subscribedChannels.remove(channelName);
      debugPrint('📡 Unsubscribed from channel: $channelName');
    }
  }

  /// Send typing indicator
  Future<void> emitTyping(int partnerId, bool isTyping) async {
    if (!_isConnected || _jwtToken == null) {
      debugPrint('⚠️ Cannot emit typing: WebSocket not connected');
      return;
    }

    try {
      final token = await ApiService.instance.getWebSocketAuthToken();

      // Send typing indicator to backend API
      await ApiService.instance.dio.post(
        '/dialogs/typing',
        data: {'partner_id': partnerId, 'is_typing': isTyping},
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );

      debugPrint('⌨️ Typing indicator sent: $isTyping to partner $partnerId');
    } catch (e) {
      debugPrint('❌ Error emitting typing: $e');
    }
  }

  /// Legacy methods for compatibility
  Future<void> subscribeToConversation(int conversationId) async {
    await subscribeToPartner(conversationId);
  }

  void unsubscribeFromConversation(int conversationId) {
    unsubscribeFromPartner(conversationId);
  }

  /// Clean up resources
  void dispose() {
    disconnect();
    _messageController.close();
    _typingController.close();
    _messageReadController.close();
    _connectionController.close();
    debugPrint('🧹 WebSocketService disposed');
  }

  /// Methods to manually trigger events (for testing or when receiving from API)
  void simulateNewMessage(Map<String, dynamic> messageData) {
    _messageController.add(messageData);
    debugPrint('🎭 Simulated new message: $messageData');
  }

  void simulateTyping(Map<String, dynamic> typingData) {
    _typingController.add(typingData);
    debugPrint('🎭 Simulated typing: $typingData');
  }

  void simulateMessageRead(Map<String, dynamic> readData) {
    _messageReadController.add(readData);
    debugPrint('🎭 Simulated message read: $readData');
  }
}
