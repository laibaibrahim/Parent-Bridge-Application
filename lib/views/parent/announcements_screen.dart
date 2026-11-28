import 'package:flutter/material.dart';

import '../../models/announcement.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import '../shared/firestore_status_panel.dart';
import 'notifications_screen.dart';
import 'parent_widgets.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';

  static const _categories = ['All', 'Exams', 'Events', 'Holidays'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final searchTerm = _searchController.text.trim().toLowerCase();
    final announcements =
        student == null
              ? <Announcement>[]
              : MockDataService.announcements.where((item) {
                  if (!item.isPublished) return false;
                  if (item.classId != student.classId) {
                    return false;
                  }
                  final matchesCategory =
                      _selectedCategory == 'All' ||
                      item.category == _selectedCategory;
                  final matchesSearch =
                      searchTerm.isEmpty ||
                      item.title.toLowerCase().contains(searchTerm) ||
                      item.body.toLowerCase().contains(searchTerm);
                  return matchesCategory && matchesSearch;
                }).toList()
          ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    return ParentPageScaffold(
      title: 'Announcements',
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NotificationsScreen(),
            ),
          ),
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
                12,
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
                24,
              ),
              children: [
                const FirestoreStatusPanel(collection: 'announcements'),
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search announcements',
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
                Wrap(
                  spacing: 8,
                  children: _categories
                      .map(
                        (category) => ParentPill(
                          label: category,
                          selected: _selectedCategory == category,
                          onTap: () =>
                              setState(() => _selectedCategory = category),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                if (announcements.isEmpty)
                  const ParentEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No announcements found',
                    message: 'Try a different search or category.',
                  )
                else
                  ...announcements.map(
                    (announcement) => _AnnouncementCard(
                      announcement: announcement,
                      onTap: () => _showAnnouncement(context, announcement),
                    ),
                  ),
              ],
            ),
    );
  }

  void _showAnnouncement(BuildContext context, Announcement announcement) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(announcement.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(announcement.body),
            const SizedBox(height: 14),
            Text(
              '${announcement.category} · ${announcement.audience}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (announcement.author != null)
              Text(
                'Posted by ${announcement.author}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement, required this.onTap});

  final Announcement announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      announcement.category.toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.primaryTeal,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${announcement.publishedAt.day}/${announcement.publishedAt.month}/${announcement.publishedAt.year}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                announcement.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 5),
              Text(
                announcement.body,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.people_outline_rounded,
                    size: 16,
                    color: AppTheme.primaryTeal,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      announcement.audience,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.deepNavy,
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
