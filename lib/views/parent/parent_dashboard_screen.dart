import 'package:flutter/material.dart';

import '../../models/announcement.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import '../shared/firestore_status_panel.dart';
import 'announcements_screen.dart';
import 'child_profile_screen.dart';
import 'notifications_screen.dart';
import 'parent_widgets.dart';
import 'performance_warnings_screen.dart';

class ParentDashboardScreen extends StatelessWidget {
  const ParentDashboardScreen({required this.onSelectTab, super.key});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final parentName = AuthService.currentProfile?.name ?? 'Sarah';
    final initials = parentName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return ParentPageScaffold(
      title: 'ParentBridge',
      titleWidget: const Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Parent',
              style: TextStyle(color: AppTheme.charcoal),
            ),
            TextSpan(
              text: 'Bridge',
              style: TextStyle(color: AppTheme.primaryTeal),
            ),
          ],
        ),
      ),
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
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onSelectTab(4),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFFE0F2EF),
              child: Text(
                initials.isEmpty ? '?' : initials,
                style: TextStyle(
                  color: AppTheme.primaryTeal,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ],
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
                10,
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
                28,
              ),
              children: [
                const FirestoreStatusPanel(collection: 'students'),
                Text(
                  'Good Morning, $parentName!',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Here’s what’s happening with ${student.name.split(' ').first} today.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                Card(
                  margin: EdgeInsets.zero,
                  color: AppTheme.deepNavy,
                  child: Padding(
                    padding: const EdgeInsets.all(17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.12,
                              ),
                              child: const Icon(
                                Icons.person_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    student.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(color: Colors.white),
                                  ),
                                  Text(
                                    student.className,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.verified_rounded,
                              color: Colors.white,
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final studentId = Text(
                              'Student ID  ${student.id}',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.white70),
                            );
                            final viewButton = TextButton(
                              onPressed: () => _openChildProfile(context),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('View Student ID'),
                            );
                            return constraints.maxWidth < 360
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      studentId,
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: viewButton,
                                      ),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      studentId,
                                      const Spacer(),
                                      viewButton,
                                    ],
                                  );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ParentMetricCard(
                        title: 'Attendance Overview',
                        value: '${student.attendancePercentage.toInt()}%',
                        subtitle: 'Present this year',
                        icon: Icons.fact_check_outlined,
                        onTap: () => onSelectTab(1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ParentMetricCard(
                        title: 'Academic Performance',
                        value:
                            '${student.averageScore.toInt()}% ${MockDataService.gradeForScore(student.averageScore)}',
                        subtitle: 'Current aggregate',
                        icon: Icons.auto_graph_rounded,
                        onTap: () => onSelectTab(2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const ParentSectionHeading(title: 'Quick Access'),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 360;
                    return GridView.count(
                      crossAxisCount: compact ? 2 : 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 8,
                      childAspectRatio: compact ? 1.35 : 0.8,
                      children: [
                        _QuickAccessTile(
                          label: 'Attendance',
                          icon: Icons.fact_check_outlined,
                          onTap: () => onSelectTab(1),
                        ),
                        _QuickAccessTile(
                          label: 'Results',
                          icon: Icons.bar_chart_rounded,
                          onTap: () => onSelectTab(2),
                        ),
                        _QuickAccessTile(
                          label: 'Announcements',
                          icon: Icons.campaign_outlined,
                          onTap: () => _openAnnouncements(context),
                        ),
                        _QuickAccessTile(
                          label: 'Chat',
                          icon: Icons.chat_bubble_outline_rounded,
                          onTap: () => onSelectTab(3),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                ParentSectionHeading(
                  title: 'Recent Announcements',
                  actionLabel: 'View all',
                  onAction: () => _openAnnouncements(context),
                ),
                const SizedBox(height: 8),
                ...MockDataService.announcements
                    .where(
                      (announcement) =>
                          announcement.isPublished &&
                          announcement.classId == student.classId,
                    )
                    .take(2)
                    .map(
                      (announcement) => _AnnouncementPreview(
                        announcement: announcement,
                        onTap: () => _openAnnouncements(context),
                      ),
                    ),
                const SizedBox(height: 14),
                Card(
                  margin: EdgeInsets.zero,
                  color: const Color(0xFFFFF8E8),
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PerformanceWarningsScreen(onSelectTab: onSelectTab),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lightbulb_outline_rounded,
                            color: Color(0xFFB7791F),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student.attendancePercentage < 75
                                      ? 'Attendance needs attention'
                                      : 'Early Warning & Support',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  '${MockDataService.warningCountForStudent(student.id)} early warning(s) · Attendance safe zone ≥ 75%',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  void _openChildProfile(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ChildProfileScreen()));
  }

  void _openAnnouncements(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnnouncementsScreen()),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppTheme.primaryTeal),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 14, // yahan size badlo
                  fontWeight: FontWeight.w600,
                  color: AppTheme.deepNavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnnouncementPreview extends StatelessWidget {
  const _AnnouncementPreview({required this.announcement, required this.onTap});

  final Announcement announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE0F2EF),
          child: Icon(Icons.campaign_outlined, color: AppTheme.primaryTeal),
        ),
        title: Text(announcement.title),
        subtitle: Text(
          announcement.body,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
