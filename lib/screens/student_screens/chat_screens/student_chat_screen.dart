import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../providers/dialog_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/custom_app_bar.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/avatar_widget.dart';
import '../../../utils/date_helper.dart';
import '../../../models/conversation.dart';
import '../../../config/env_config.dart';

/// Student Chat Screen - Enhanced version with real-time messaging
class StudentChatScreen extends StatefulWidget {
  final int advisorId;
  final String advisorName;
  final String? advisorAvatar;

  const StudentChatScreen({
    super.key,
    required this.advisorId,
    required this.advisorName,
    this.advisorAvatar,
  });

  @override
  State<StudentChatScreen> createState() => _StudentChatScreenState();
}

class _StudentChatScreenState extends State<StudentChatScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  File? _selectedFile;
  PlatformFile? _selectedPlatformFile; // For web support

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeChat();
    });

    // Add listener for automatic scrolling on new messages
    context.read<DialogProvider>().addListener(_onMessagesChanged);
  }

  Future<void> _initializeChat() async {
    debugPrint(
      '🏗️ StudentChatScreen: Initializing chat with advisor ${widget.advisorId}',
    );

    final provider = context.read<DialogProvider>();

    // Create a conversation object if not exists
    if (provider.currentConversation?.partnerId != widget.advisorId) {
      debugPrint(
        '📞 StudentChatScreen: Selecting conversation with advisor ${widget.advisorId}',
      );

      // Select conversation to enable WebSocket subscription
      final conversation = Conversation(
        conversationId: 0, // Will be set by backend
        partnerId: widget.advisorId,
        partnerName: widget.advisorName,
        partnerType: 'advisor',
        partnerAvatar: widget.advisorAvatar,
        unreadCount: 0,
      );
      await provider.selectConversation(conversation);
    }

    await _loadMessages();
    debugPrint('✅ StudentChatScreen: Chat initialization completed');
  }

  void _onMessagesChanged() {
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: widget.advisorName,
        backgroundColor: Theme.of(context).colorScheme.primary,
        actions: [
          IconButton(
            icon: Icon(
              Icons.info_outline,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
            onPressed: () {
              // TODO: Show advisor info
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: Consumer<DialogProvider>(
              builder: (context, provider, child) {
                if (provider.isLoadingMessages) {
                  return const Center(child: LoadingIndicator());
                }

                if (provider.error != null) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          provider.error!,
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyLarge?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            provider.clearError();
                            _loadMessages();
                          },
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  );
                }

                final messages = provider.messages;
                final currentUserRole = context.read<AuthProvider>().userRole;

                if (messages.isEmpty) {
                  return const EmptyState(
                    message: 'Chưa có tin nhắn',
                    title: 'Chưa có tin nhắn',
                    subtitle: 'Bắt đầu cuộc trò chuyện với giảng viên của bạn',
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isFromMe = message.isSentByMe(
                      currentUserRole ?? 'student',
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _MessageBubble(
                        message: message,
                        isFromMe: isFromMe,
                        partnerName: widget.advisorName,
                        partnerAvatar: widget.advisorAvatar,
                        onDelete:
                            isFromMe
                                ? () => _deleteMessage(message.messageId)
                                : null,
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // File Preview (if file is selected)
          if (_selectedFile != null || _selectedPlatformFile != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Theme.of(context).colorScheme.surfaceVariant,
              child: Row(
                children: [
                  const Icon(Icons.attach_file, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedFile != null
                          ? _selectedFile!.path.split('/').last
                          : _selectedPlatformFile?.name ?? 'File',
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () {
                      setState(() {
                        _selectedFile = null;
                        _selectedPlatformFile = null;
                      });
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

          // Message Input
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file),
                  onPressed: _pickFile,
                  tooltip: 'Đính kèm file',
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Nhập tin nhắn...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    maxLines: null,
                  ),
                ),
                const SizedBox(width: 8),
                Consumer<DialogProvider>(
                  builder: (context, provider, child) {
                    return IconButton(
                      onPressed: provider.isSending ? null : _sendMessage,
                      icon:
                          provider.isSending
                              ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Icon(Icons.send),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor:
                            Theme.of(context).colorScheme.onPrimary,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadMessages() async {
    debugPrint('📥 StudentChatScreen: Loading messages...');

    final provider = context.read<DialogProvider>();
    await provider.fetchMessages();
    _scrollToBottom();

    debugPrint('📬 StudentChatScreen: Messages loaded successfully');
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  Future<void> _pickFile() async {
    try {
      debugPrint('📎 StudentChatScreen: Starting file picker...');
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: kIsWeb, // On web, we need bytes
      );

      debugPrint('📎 StudentChatScreen: File picker result: ${result != null ? "not null" : "null"}');
      if (result != null) {
        debugPrint('📎 StudentChatScreen: Files count: ${result.files.length}');
      }

      if (!mounted) {
        debugPrint('⚠️ StudentChatScreen: Widget not mounted, returning');
        return;
      }
      
      if (result != null && result.files.isNotEmpty) {
        final platformFile = result.files.single;
        debugPrint('📎 StudentChatScreen: Selected file name: ${platformFile.name}');
        
        if (kIsWeb) {
          // Web platform: use PlatformFile with bytes
          if (platformFile.bytes != null) {
            if (mounted) {
              setState(() {
                _selectedPlatformFile = platformFile;
                _selectedFile = null;
              });
            }
            debugPrint('✅ StudentChatScreen: File selected successfully (web): ${platformFile.name}, size: ${platformFile.size} bytes');
          } else {
            debugPrint('❌ StudentChatScreen: File bytes is null on web');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Không thể đọc file này')),
              );
            }
          }
        } else {
          // Native platform: use File with path
          final path = platformFile.path;
          debugPrint('📎 StudentChatScreen: Selected file path: $path');
          if (path != null) {
            if (mounted) {
              setState(() {
                _selectedFile = File(path);
                _selectedPlatformFile = null;
              });
            }
            debugPrint('✅ StudentChatScreen: File selected successfully (native): ${_selectedFile?.path}');
          } else {
            debugPrint('❌ StudentChatScreen: File path is null on native platform');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Không thể truy cập file này')),
              );
            }
          }
        }
      } else {
        debugPrint('ℹ️ StudentChatScreen: No file selected (user cancelled or no files)');
      }
    } catch (e, stackTrace) {
      debugPrint('❌ StudentChatScreen: Error picking file: $e');
      debugPrint('❌ StudentChatScreen: Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi chọn file: $e')),
        );
      }
    }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();
    if (content.isEmpty && _selectedFile == null && _selectedPlatformFile == null) return;

    debugPrint(
      '📤 StudentChatScreen: Sending message to advisor ${widget.advisorId}',
    );

    final provider = context.read<DialogProvider>();
    final success = await provider.sendMessage(
      partnerId: widget.advisorId,
      content: content,
      attachment: _selectedFile,
      platformFile: _selectedPlatformFile,
    );

    if (success) {
      _messageController.clear();
      setState(() {
        _selectedFile = null;
        _selectedPlatformFile = null;
      });
      _scrollToBottom();
      debugPrint('✅ StudentChatScreen: Message sent successfully');
    } else {
      debugPrint('❌ StudentChatScreen: Failed to send message');
      if (mounted && provider.error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(provider.error!)));
      }
    }
  }

  Future<void> _deleteMessage(int messageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xóa tin nhắn'),
            content: const Text('Bạn có chắc chắn muốn xóa tin nhắn này?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Xóa'),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
    );

    if (confirmed == true) {
      final provider = context.read<DialogProvider>();
      await provider.deleteMessage(messageId);
    }
  }

  @override
  void dispose() {
    final provider = context.read<DialogProvider>();
    provider.removeListener(_onMessagesChanged);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}

// Message Bubble Widget
class _MessageBubble extends StatelessWidget {
  final dynamic message; // DialogMessage
  final bool isFromMe;
  final String partnerName;
  final String? partnerAvatar;
  final VoidCallback? onDelete;

  const _MessageBubble({
    required this.message,
    required this.isFromMe,
    required this.partnerName,
    this.partnerAvatar,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isFromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onDelete != null ? _showDeleteDialog : null,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.7,
          ),
          margin: EdgeInsets.only(
            left: isFromMe ? 64 : 0,
            right: isFromMe ? 0 : 64,
          ),
          child: Column(
            crossAxisAlignment:
                isFromMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // Avatar and name for partner messages
              if (!isFromMe) ...[
                Row(
                  children: [
                    AvatarWidget(
                      name: partnerName,
                      size: 24,
                      imageUrl: partnerAvatar,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      partnerName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],

              // Message bubble
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      isFromMe
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.content.isNotEmpty) ...[
                      Text(
                        message.content,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color:
                              isFromMe
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (message.hasAttachment) const SizedBox(height: 8),
                    ],
                    // File attachment
                    if (message.hasAttachment) ...[
                      GestureDetector(
                        onTap: () async {
                          final url = message.attachmentUrl ?? 
                              (message.attachmentPath != null 
                                  ? '${EnvConfig.storageBaseUrl}/storage/${message.attachmentPath}'
                                  : null);
                          if (url != null) {
                            final uri = Uri.parse(url);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isFromMe
                                ? Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.1)
                                : Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.attach_file,
                                size: 20,
                                color: isFromMe
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  message.attachmentName ?? 
                                      message.attachmentPath?.split('/').last ?? 
                                      'File đính kèm',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: isFromMe
                                        ? Theme.of(context).colorScheme.onPrimary
                                        : Theme.of(context).colorScheme.onSurfaceVariant,
                                    decoration: TextDecoration.underline,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateHelper.formatTime(message.sentAt),
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(
                            color:
                                isFromMe
                                    ? Theme.of(context).colorScheme.onPrimary
                                        .withValues(alpha: 0.7)
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant
                                        .withValues(alpha: 0.7),
                          ),
                        ),
                        if (isFromMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            message.isRead == true
                                ? Icons.done_all
                                : Icons.done,
                            size: 16,
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimary.withValues(alpha: 0.7),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog() {
    if (onDelete != null) {
      onDelete!();
    }
  }
}
