import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/dialog_provider.dart';
import '../../../widgets/custom_app_bar.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/avatar_widget.dart';
import 'student_chat_screen.dart';

class StudentConversationsScreen extends StatefulWidget {
  const StudentConversationsScreen({super.key});

  @override
  State<StudentConversationsScreen> createState() =>
      _StudentConversationsScreenState();
}

class _StudentConversationsScreenState
    extends State<StudentConversationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConversations();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Cuộc trò chuyện',
        backgroundColor: Colors.blue,
      ),
      body: RefreshIndicator(
        onRefresh: _loadConversations,
        child: Consumer<DialogProvider>(
          builder: (context, provider, child) {
            if (provider.isLoadingConversations) {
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
                      color: Colors.red.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      provider.error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        provider.clearError();
                        _loadConversations();
                      },
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              );
            }

            if (provider.conversations.isEmpty) {
              return const EmptyState(
                message: 'Chưa có cuộc hội thoại',
                title: 'Chưa có cuộc hội thoại',
                subtitle: 'Chưa có cuộc trò chuyện nào được tạo',
              );
            }

            return ListView.builder(
              itemCount: provider.conversations.length,
              itemBuilder: (context, index) {
                final conversation = provider.conversations[index];
                return ListTile(
                  onTap: () {
                    // Navigate to chat screen
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => StudentChatScreen(
                              advisorId: conversation.partnerId,
                              advisorName: conversation.partnerName,
                              advisorAvatar: conversation.partnerAvatar,
                            ),
                      ),
                    );
                  },
                  leading: AvatarWidget(
                    name: conversation.partnerName,
                    size: 48,
                    imageUrl: conversation.partnerAvatar,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.partnerName,
                          style: TextStyle(
                            fontWeight:
                                conversation.unreadCount > 0
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (conversation.lastMessageTime != null)
                        Text(
                          _formatTime(conversation.lastMessageTime!),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (conversation.className != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${conversation.partnerCode} • ${conversation.className}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                      if (conversation.lastMessage != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          conversation.lastMessage!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color:
                                conversation.unreadCount > 0
                                    ? Colors.black87
                                    : Colors.grey.shade600,
                            fontWeight:
                                conversation.unreadCount > 0
                                    ? FontWeight.w500
                                    : FontWeight.normal,
                          ),
                        ),
                      ],
                    ],
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  trailing:
                      conversation.unreadCount > 0
                          ? Container(
                            width: 18,
                            height: 18,
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                conversation.unreadCount > 9
                                    ? '9+'
                                    : '${conversation.unreadCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                          : null,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _loadConversations() async {
    final provider = context.read<DialogProvider>();
    await provider.fetchConversations();
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inDays == 0) {
      return DateFormat('HH:mm').format(dateTime);
    } else if (diff.inDays == 1) {
      return 'Hôm qua';
    } else if (diff.inDays < 7) {
      return DateFormat('EEEE').format(dateTime);
    } else {
      return DateFormat('dd/MM').format(dateTime);
    }
  }
}
