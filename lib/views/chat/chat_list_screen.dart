import 'package:flutter/material.dart';

import '../../models/conversation_thread.dart';
import '../../models/student.dart';
import '../../models/user_role.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'chat_conversation_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({
    required this.currentUserRole,
    this.onBackToHome,
    super.key,
  });

  final UserRole currentUserRole;
  final VoidCallback? onBackToHome;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  static const _filters = ['All', 'Unread'];
  final _searchController = TextEditingController();
  String _selectedFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    return ValueListenableBuilder<int>(
      valueListenable: MockDataService.chatUpdates,
      builder: (context, revision, child) {
        final conversations =
            MockDataService.conversationsFor(
              widget.currentUserRole,
              viewerId: _currentUserId,
            ).where(_matchesFilter).toList()..sort((first, second) {
              final firstSentAt = MockDataService.latestMessageForConversation(
                first.id,
              )?.sentAt;
              final secondSentAt = MockDataService.latestMessageForConversation(
                second.id,
              )?.sentAt;
              return (secondSentAt ?? DateTime(1970)).compareTo(
                firstSentAt ?? DateTime(1970),
              );
            });
        final query = _searchController.text.trim().toLowerCase();
        final filteredConversations = conversations.where((thread) {
          return query.isEmpty ||
              thread.participantName.toLowerCase().contains(query);
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Messages'),
            leading: widget.onBackToHome == null
                ? null
                : IconButton(
                    tooltip: 'Back to home',
                    onPressed: widget.onBackToHome,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
            automaticallyImplyLeading: widget.onBackToHome == null,
            actions: [
              IconButton(
                tooltip: 'New conversation',
                onPressed: _startConversation,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
              8,
              MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
              22,
            ),
            children: [
              const FirestoreStatusPanel(collection: 'chats'),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search conversations',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _filters
                      .map(
                        (filter) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _ChatFilterChip(
                            label: filter,
                            selected: _selectedFilter == filter,
                            onTap: () =>
                                setState(() => _selectedFilter = filter),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 12),
              if (filteredConversations.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 44, horizontal: 24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.forum_outlined,
                        size: 42,
                        color: AppTheme.primaryTeal,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No conversations found',
                        style: TextStyle(
                          color: AppTheme.deepNavy,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Try another filter or search term.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...filteredConversations.map(
                  (thread) => _ConversationCard(
                    thread: thread,
                    currentUserRole: widget.currentUserRole,
                    currentUserId: _currentUserId,
                    onTap: () => _openConversation(context, thread),
                    onDelete: () => _deleteConversation(thread),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deleteConversation(ConversationThread thread) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete conversation?'),
        content: const Text(
          'This conversation will be removed from your list. '
          'The other participant will still see it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await FirestoreService.instance.hideConversationForCurrentUser(
        chatId: thread.id,
        userId: _currentUserId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conversation deleted from your list.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete conversation: $error')),
      );
    }
  }

  bool _matchesFilter(ConversationThread thread) {
    switch (_selectedFilter) {
      case 'Unread':
        return MockDataService.unreadCountForConversation(
              conversationId: thread.id,
              viewerRole: widget.currentUserRole,
              viewerId: _currentUserId,
            ) >
            0;
      default:
        return true;
    }
  }

  void _openConversation(BuildContext context, ConversationThread thread) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationScreen(
          conversationId: thread.id,
          currentUserRole: widget.currentUserRole,
        ),
      ),
    );
  }

  Future<void> _startConversation() async {
    final linkedStudent = _studentForId(AuthService.linkedStudentId);
    final currentClassId =
        _normalizedClassId(AuthService.currentClassId) ??
        (widget.currentUserRole == UserRole.parent
            ? _normalizedClassId(linkedStudent?.classId)
            : _normalizedClassId(AuthService.teacherClassId));
    final recipientRole = widget.currentUserRole == UserRole.parent
        ? UserRole.teacher
        : UserRole.parent;
    final contactsFuture = currentClassId == null
        ? Future.value(<UserProfile>[])
        : FirestoreService.instance.getChatContacts(
            classId: currentClassId,
            role: recipientRole,
          );
    final recipient = await showModalBottomSheet<UserProfile>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New conversation',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose someone to message.',
                  style: Theme.of(sheetContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (_) {
                    if (mounted) setState(() {});
                  },
                  decoration: InputDecoration(
                    hintText: 'Search conversations',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, child) {
                    final query = value.text.trim().toLowerCase();
                    return FutureBuilder<List<UserProfile>>(
                      future: contactsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'Could not load contacts: ${snapshot.error}',
                              style: const TextStyle(color: Colors.red),
                            ),
                          );
                        }
                        final recipients =
                            (snapshot.data ?? const <UserProfile>[])
                                .where(
                                  (profile) =>
                                      profile.id != _currentUserId &&
                                      profile.role == recipientRole &&
                                      _matchesContact(profile, query),
                                )
                                .toList();
                        if (recipients.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: Text(
                                query.isNotEmpty
                                    ? 'No contacts match your search.'
                                    : currentClassId == null
                                    ? 'A class must be assigned before starting a conversation.'
                                    : widget.currentUserRole == UserRole.teacher
                                    ? 'No parent contacts are available for your class.'
                                    : 'No teacher contacts are available for your class.',
                              ),
                            ),
                          );
                        }
                        return Flexible(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight:
                                  MediaQuery.sizeOf(sheetContext).height * 0.55,
                            ),
                            child: ListView.separated(
                              itemCount: recipients.length,
                              separatorBuilder: (context, index) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final recipient = recipients[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: AppTheme.primaryTeal
                                        .withValues(alpha: 0.12),
                                    child: Text(
                                      _initials(recipient.name),
                                      style: const TextStyle(
                                        color: AppTheme.primaryTeal,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  title: Text(recipient.name),
                                  subtitle: Text(
                                    _contactSubtitle(recipient, currentClassId),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () =>
                                      Navigator.of(sheetContext).pop(recipient),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || recipient == null) return;
    final existing = MockDataService.conversationsFor(
      widget.currentUserRole,
      viewerId: _currentUserId,
    ).where((thread) => thread.participantId == recipient.id);
    if (existing.isNotEmpty) {
      _openConversation(context, existing.first);
      return;
    }

    final currentUser =
        AuthService.currentProfile ??
        (widget.currentUserRole == UserRole.parent
            ? MockDataService.parent
            : MockDataService.teacher);
    final parent = widget.currentUserRole == UserRole.parent
        ? currentUser
        : recipient;
    final teacher = widget.currentUserRole == UserRole.teacher
        ? currentUser
        : recipient;
    final studentId = parent.studentId?.trim().toUpperCase() ?? '';
    Student? student;
    try {
      student = studentId.isEmpty
          ? null
          : await FirestoreService.instance.getStudentById(studentId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not verify the student: $error')),
        );
      }
      return;
    }
    if (student == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No student record found for ID: '
              '${studentId.isEmpty ? '(not assigned)' : studentId}',
            ),
          ),
        );
      }
      return;
    }
    if (widget.currentUserRole == UserRole.teacher &&
        _normalizedClassId(student.classId) !=
            _normalizedClassId(AuthService.teacherClassId)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This student is outside your class.')),
        );
      }
      return;
    }
    try {
      final existingChats = await FirestoreService.instance.getChats(
        widget.currentUserRole,
        viewerId: _currentUserId,
        classId: student.classId,
        studentId: student.id,
      );
      final existingThread = existingChats.where(
        (thread) => thread.participantId == recipient.id,
      );
      if (existingThread.isNotEmpty) {
        final thread = existingThread.first;
        MockDataService.chatConversations
          ..removeWhere(
            (cached) =>
                cached.id == thread.id &&
                cached.ownerId == _currentUserId &&
                cached.participantRole != widget.currentUserRole,
          )
          ..add(thread);
        MockDataService.chatUpdates.value++;
        if (mounted) _openConversation(context, thread);
        return;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load conversation: $error')),
      );
      return;
    }
    final id =
        'chat_${parent.id.length}_${parent.id}_'
        '${teacher.id.length}_${teacher.id}';
    final thread = ConversationThread(
      id: id,
      participantId: recipient.id,
      participantName: recipient.name,
      participantRole: recipient.role,
      roleLabel: recipient.title,
      studentContext:
          '${student.name} · ${student.className} · ID: ${student.id}',
      ownerId: _currentUserId,
      classId: student.classId,
    );
    try {
      await FirestoreService.instance.createChat(
        id: id,
        parentId: parent.id,
        parentName: parent.name,
        teacherId: teacher.id,
        teacherName: teacher.name,
        studentId: student.id,
        studentName: student.name,
        className: student.className,
        classId: student.classId,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create conversation: $error')),
      );
      return;
    }
    if (!mounted) return;
    _openConversation(context, thread);
  }

  String get _currentUserId =>
      AuthService.currentProfile?.id ??
      (widget.currentUserRole == UserRole.parent
          ? MockDataService.parent.id
          : MockDataService.teacher.id);

  Student? _studentForId(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    for (final student in MockDataService.students) {
      if (student.id.trim().toUpperCase() == id.trim().toUpperCase()) {
        return student;
      }
    }
    return null;
  }

  String _contactSubtitle(UserProfile profile, String? currentClassId) {
    if (widget.currentUserRole != UserRole.teacher) return profile.title;
    final studentId = profile.studentId?.trim().toUpperCase() ?? '';
    if (studentId.isEmpty) return 'Student not linked yet';
    final student = _studentForId(studentId);
    if (student == null) return 'Student record not found for ID: $studentId';
    if (_normalizedClassId(student.classId) != currentClassId) {
      return 'Linked student is outside your class';
    }
    return 'Linked to ${student.name} · ${student.className} · ID: ${student.id}';
  }

  bool _matchesContact(UserProfile profile, String query) {
    return query.isEmpty || profile.name.toLowerCase().contains(query);
  }

  String? _normalizedClassId(String? classId) {
    final normalized = classId?.trim().toUpperCase();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({
    required this.thread,
    required this.currentUserRole,
    required this.currentUserId,
    required this.onTap,
    required this.onDelete,
  });

  final ConversationThread thread;
  final UserRole currentUserRole;
  final String currentUserId;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final latest = MockDataService.latestMessageForConversation(thread.id);
    final unreadCount = MockDataService.unreadCountForConversation(
      conversationId: thread.id,
      viewerRole: currentUserRole,
      viewerId: currentUserId,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: AppTheme.primaryTeal.withValues(alpha: 0.12),
                child: Text(
                  _initials(thread.participantName),
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            thread.participantName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (latest != null)
                          Text(
                            _formatTimestamp(latest.sentAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            latest?.body ?? 'Start a conversation',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        if (unreadCount > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryTeal,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              PopupMenuButton<String>(
                tooltip: 'Conversation options',
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Delete conversation'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatFilterChip extends StatelessWidget {
  const _ChatFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.13),
      labelStyle: TextStyle(
        color: selected ? AppTheme.primaryTeal : AppTheme.deepNavy,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      side: BorderSide(
        color: selected ? AppTheme.primaryTeal : AppTheme.border,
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

String _formatTimestamp(DateTime dateTime) {
  final now = DateTime.now();
  if (dateTime.year == now.year &&
      dateTime.month == now.month &&
      dateTime.day == now.day) {
    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
  return '${dateTime.day}/${dateTime.month}';
}
