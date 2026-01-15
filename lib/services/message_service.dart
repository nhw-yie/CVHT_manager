import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';

class MessageService {
  String get baseUrl => EnvConfig.messageServiceBaseUrl;
  String? jwtToken;

  MessageService({required this.jwtToken});

  // Gửi tin nhắn text
  Future<Map<String, dynamic>> sendMessage({
    required String partnerId,
    required String content,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/messages/send'),
      headers: {
        'Authorization': 'Bearer $jwtToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'partner_id': partnerId,
        'content': content,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to send message');
    }
  }

  // Gửi tin nhắn với file
  Future<Map<String, dynamic>> sendMessageWithFile({
    required String partnerId,
    required String content,
    required File file,
  }) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/messages/send'),
    );

    request.headers['Authorization'] = 'Bearer $jwtToken';
    request.fields['partner_id'] = partnerId;
    request.fields['content'] = content;
    
    request.files.add(
      await http.MultipartFile.fromPath('attachment', file.path),
    );

    final response = await request.send();
    final responseData = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      return jsonDecode(responseData);
    } else {
      throw Exception('Failed to send message with file');
    }
  }

  // Lấy danh sách tin nhắn
  Future<List<dynamic>> getMessages(String partnerId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/messages?partner_id=$partnerId'),
      headers: {
        'Authorization': 'Bearer $jwtToken',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['data'];
    } else {
      throw Exception('Failed to load messages');
    }
  }

  // Gửi typing indicator
  Future<void> sendTypingIndicator({
    required String partnerId,
    required bool isTyping,
  }) async {
    await http.post(
      Uri.parse('$baseUrl/messages/typing'),
      headers: {
        'Authorization': 'Bearer $jwtToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'partner_id': partnerId,
        'is_typing': isTyping,
      }),
    );
  }

  // Đánh dấu đã đọc
  Future<void> markAsRead(String messageId) async {
    await http.put(
      Uri.parse('$baseUrl/messages/$messageId/read'),
      headers: {
        'Authorization': 'Bearer $jwtToken',
      },
    );
  }
}