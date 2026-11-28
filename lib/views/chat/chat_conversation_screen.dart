
import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/chat_message.dart';
import '../../models/conversation_thread.dart';
import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({
    required this.conversationId,
    required this.currentUserRole,
    super.key,
  });

  final String conversationId;
  final UserRole currentUserRole;

  @override
  State<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  bool _isSending = false;
  final Set<String> _deletingMessageIds = {};

  ConversationThread get _thread => MockDataService.conversationFor(
        conversationId: widget.conversationId,
        viewerRole: widget.currentUserRole,
        viewerId: _currentUserId,
      );

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      MockDataService.markConversationRead(
        conversationId: widget.conversationId,
        viewerRole: widget.currentUserRole,
        viewerId: _currentUserId,
      );

      unawaited(_markMessagesRead());

      if (_scrollController.hasClients) {
        _scrollController.jumpTo(
          _scrollController.position.maxScrollExtent,
        );
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final thread = _thread;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor:
                  AppTheme.primaryTeal.withValues(alpha: 0.12),
              child: Text(
                _initials(thread.participantName),
                style: const TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.participantName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: AppTheme.charcoal),
                  ),
                  Text(
                    thread.roleLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: const Color(0xFF667085)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 360 ? 12 : 16,
                8,
                MediaQuery.sizeOf(context).width < 360 ? 12 : 16,
                6,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: AppTheme.primaryTeal.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.school_outlined,
                    size: 18,
                    color: AppTheme.primaryTeal,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      thread.studentContext,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.deepNavy,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<int>(
                valueListenable: MockDataService.chatUpdates,
                builder: (context, revision, child) {
                  final messages =
                      MockDataService.messagesForConversation(
                    widget.conversationId,
                  ).where(
                    (message) =>
                        message.senderId == _currentUserId ||
                        message.recipientId == _currentUserId,
                  ).toList();

                  return ListView(
                    key: PageStorageKey<String>(
                      widget.conversationId,
                    ),
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      16,
                    ),
                    children: [
                      FirestoreStatusPanel(
                        collection:
                            'chat_messages_${widget.conversationId}',
                      ),
                      ..._buildMessageItems(messages),
                    ],
                  );
                },
              ),
            ),
            _MessageComposer(
              controller: _messageController,
              isSending: _isSending,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMessageItems(List<ChatMessage> messages) {
    if (messages.isEmpty) {
      return const [
        SizedBox(height: 60),
        Center(
          child: Text('Start the conversation with a message.'),
        ),
      ];
    }

    final items = <Widget>[];
    DateTime? previousDate;
    final currentUserId = _currentUserId;

    for (final message in messages) {
      final messageDate = DateTime(
        message.sentAt.year,
        message.sentAt.month,
        message.sentAt.day,
      );

      if (previousDate == null ||
          !_sameDate(previousDate, messageDate)) {
        items.add(_DateDivider(date: messageDate));
        previousDate = messageDate;
      }

      items.add(
        _MessageBubble(
          message: message,
          isOutgoing: message.senderId == currentUserId,
          isDeleting: _deletingMessageIds.contains(message.id),
          onDelete:
              message.senderId == currentUserId && !message.isDeleted
                  ? () => _deleteMessage(message)
                  : null,
        ),
      );
    }

    return items;
  }

  Future<void> _deleteMessage(ChatMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text(
          'This message will be replaced with '
          '“This message was deleted” for both participants.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingMessageIds.add(message.id));

    try {
      await FirestoreService.instance.deleteChatMessage(
        chatId: widget.conversationId,
        messageId: message.id,
        userId: _currentUserId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Message deleted.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not delete message: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _deletingMessageIds.remove(message.id));
      }
    }
  }

  Future<void> _sendMessage() async {
    final body = _messageController.text.trim();

    if (body.isEmpty || _isSending) return;

    _messageController.clear();
    setState(() => _isSending = true);

    ChatMessage? message;

    try {
      final sentMessage = await MockDataService.sendChatMessage(
        conversationId: widget.conversationId,
        senderRole: widget.currentUserRole,
        body: body,
        senderId: _currentUserId,
      );

      message = sentMessage;

      await FirestoreService.instance.saveMessage(sentMessage);

      if (!mounted) return;

      setState(() => _isSending = false);
    } catch (error) {
      if (message != null) {
        MockDataService.removeChatMessage(message.id);
      }

      if (!mounted) return;

      _messageController.text = body;
      setState(() => _isSending = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send message: $error'),
        ),
      );

      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _markMessagesRead() async {
    try {
      await FirestoreService.instance.markMessagesRead(
        chatId: widget.conversationId,
        recipientId: _currentUserId,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not mark messages read: $error'),
        ),
      );
    }
  }

  bool _sameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  String get _currentUserId =>
      AuthService.currentProfile?.id ??
      (widget.currentUserRole == UserRole.parent
          ? MockDataService.parent.id
          : MockDataService.teacher.id);
}

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 360 ? 8 : 14,
            10,
            MediaQuery.sizeOf(context).width < 360 ? 8 : 12,
            10,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: 'Write a message',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(
                        color: AppTheme.border,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(
                        color: AppTheme.border,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send message',
                onPressed: isSending ? null : onSend,
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.primaryTeal,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                icon: isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        size: 20,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final label = _sameDate(date, today)
        ? 'Today'
        : _sameDate(date, yesterday)
            ? 'Yesterday'
            : '${_monthName(date.month)} ${date.day}, ${date.year}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          const Expanded(
            child: Divider(color: AppTheme.border),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const Expanded(
            child: Divider(color: AppTheme.border),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isOutgoing,
    required this.isDeleting,
    this.onDelete,
  });

  final ChatMessage message;
  final bool isOutgoing;
  final bool isDeleting;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final deleted = message.isDeleted;

    return Align(
      alignment:
          isOutgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 7),
        decoration: BoxDecoration(
          color: isOutgoing
              ? const Color(0xFFE0F2EF)
              : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft:
                Radius.circular(isOutgoing ? 16 : 4),
            bottomRight:
                Radius.circular(isOutgoing ? 4 : 16),
          ),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 4,
                      bottom: 2,
                    ),
                    child: Text(
                      deleted
                          ? 'This message was deleted'
                          : message.body,
                      style: TextStyle(
                        color: deleted
                            ? const Color(0xFF667085)
                            : AppTheme.deepNavy,
                        fontSize: 14,
                        fontStyle: deleted
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ),
                ),
                if (onDelete != null && !deleted)
                  PopupMenuButton<String>(
                    tooltip: 'Message options',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                    ),
                    iconSize: 19,
                    onSelected: (value) {
                      if (value == 'delete') {
                        onDelete!();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            SizedBox(width: 8),
                            Text('Delete message'),
                          ],
                        ),
                      ),
                    ],
                    child: isDeleting
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          )
                        : const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(
                              Icons.more_vert,
                              size: 19,
                            ),
                          ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTime(message.sentAt),
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(
                        color: const Color(0xFF667085),
                      ),
                ),

                // non-deleted messages 
                if (isOutgoing && !deleted) ...[
                  const SizedBox(width: 6),
                  Text(
                    message.isRead ? 'Read' : 'Sent',
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(
                          color: message.isRead
                              ? AppTheme.primaryTeal
                              : const Color(0xFF667085),
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    message.isRead
                        ? Icons.done_all
                        : Icons.check,
                    size: 14,
                    color: message.isRead
                        ? AppTheme.primaryTeal
                        : const Color(0xFF667085),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  return name
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => part[0])
      .take(2)
      .join()
      .toUpperCase();
}

String _formatTime(DateTime dateTime) {
  final hour =
      dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
  final minute = dateTime.minute.toString().padLeft(2, '0');
  final period = dateTime.hour < 12 ? 'AM' : 'PM';

  return '$hour:$minute $period';
}

String _monthName(int month) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  return months[month - 1];
}

bool _sameDate(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;
