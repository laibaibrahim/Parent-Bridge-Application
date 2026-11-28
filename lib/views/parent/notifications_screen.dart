import 'package:flutter/material.dart';

import '../../models/app_notification.dart';
import '../../models/user_profile.dart';
import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'parent_widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _filters = ['All', 'Unread', 'Important'];

  late final UserProfile? _profile;
  late final Stream<List<AppNotification>> _notificationStream;
  String _selectedFilter = 'All';
  List<AppNotification> _notifications = [];

  @override
  void initState() {
    super.initState();
    _profile = AuthService.currentProfile;
    _notificationStream = _profile == null
        ? Stream.value(<AppNotification>[])
        : FirestoreService.instance.watchNotifications(_profile);
  }

  @override
  Widget build(BuildContext context) {
    return ParentPageScaffold(
      title: 'Notifications',
      actions: _profile?.role == UserRole.parent
          ? [
              IconButton(
                tooltip: 'Mark all read',
                onPressed:
                    _notifications.any((notification) => !notification.isRead)
                    ? _markAllRead
                    : null,
                icon: const Icon(Icons.done_all_rounded),
              ),
              const SizedBox(width: 4),
            ]
          : null,
      body: StreamBuilder<List<AppNotification>>(
        stream: _notificationStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: ParentEmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Notifications unavailable',
                message: 'Could not load notifications: ${snapshot.error}',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          _notifications = snapshot.data!;
          final notifications = _notifications.where((notification) {
            switch (_selectedFilter) {
              case 'Unread':
                return !notification.isRead;
              case 'Important':
                return notification.isImportant;
              default:
                return true;
            }
          }).toList();

          return ListView(
            padding: EdgeInsets.fromLTRB(
              MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              12,
              MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              24,
            ),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _filters
                    .map(
                      (filter) => ParentPill(
                        label: filter,
                        selected: _selectedFilter == filter,
                        onTap: () => setState(() => _selectedFilter = filter),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              if (notifications.isEmpty)
                const ParentEmptyState(
                  icon: Icons.notifications_off_outlined,
                  title: 'You’re all caught up',
                  message: 'There are no notifications in this filter.',
                )
              else
                ...notifications.map(
                  (notification) => _NotificationCard(
                    notification: notification,
                    onTap: () => _showNotification(notification),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _markAllRead() async {
    final profile = _profile;
    if (profile == null) return;
    try {
      await FirestoreService.instance.markNotificationsRead(
        profile: profile,
        notificationIds: _notifications
            .where((notification) => !notification.isRead)
            .map((notification) => notification.id),
      );
    } catch (error) {
      _showError('Could not mark notifications as read: $error');
    }
  }

  Future<void> _showNotification(AppNotification notification) async {
    final profile = _profile;
    if (profile != null &&
        !notification.isRead &&
        profile.role == UserRole.parent) {
      try {
        await FirestoreService.instance.markNotificationsRead(
          profile: profile,
          notificationIds: [notification.id],
        );
      } catch (error) {
        _showError('Could not mark notification as read: $error');
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(notification.title),
        content: SingleChildScrollView(child: Text(notification.message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (notification.category) {
      'Exam Results' => Icons.assignment_turned_in_outlined,
      'Attendance' => Icons.fact_check_outlined,
      'Announcements' => Icons.campaign_outlined,
      _ => Icons.notifications_outlined,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: notification.isRead ? Colors.white : const Color(0xFFF0FAF8),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryTeal.withValues(alpha: 0.12),
          child: Icon(icon, color: AppTheme.primaryTeal),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                notification.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (notification.isImportant)
              const Icon(
                Icons.priority_high_rounded,
                size: 18,
                color: Color(0xFFD64545),
              ),
            if (!notification.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(left: 5),
                decoration: const BoxDecoration(
                  color: AppTheme.primaryTeal,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(notification.message),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
