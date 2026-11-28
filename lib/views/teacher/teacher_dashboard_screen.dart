import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../../services/teacher_class_scope.dart';
import '../chat/chat_list_screen.dart';
import '../parent/notifications_screen.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'add_student_results_screen.dart';
import 'manage_announcements_screen.dart';
import 'teacher_widgets.dart';

class TeacherDashboardScreen extends StatelessWidget {
  const TeacherDashboardScreen({
    required this.onSelectTab,
    required this.onOpenScanner,
    super.key,
  });

  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenScanner;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);

    final classScope = TeacherClassScope.of(context);
    final classId = classScope.selectedClassId;
    final assignedClasses = classScope.assignedClassIds;

    final classStudents = MockDataService.studentsForClass(classId);
    final counts = MockDataService.attendanceCountsForToday(classId: classId);

    final teacher = AuthService.currentProfile ?? MockDataService.teacher;

    final initials = teacher.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return TeacherPageScaffold(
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
        IconButton(
          tooltip: 'Teacher profile',
          onPressed: () => onSelectTab(4),
          icon: CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFE0F2EF),
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                color: AppTheme.primaryTeal,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
          10,
          MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
          28,
        ),
        children: [
          const FirestoreStatusPanel(collection: 'students'),

          Text(
            'Good Morning, ${teacher.name}!',
            style: Theme.of(context).textTheme.headlineMedium,
          ),

          const SizedBox(height: 12),

          // Teacher class selection
          if (assignedClasses.isNotEmpty) ...[
            const Text(
              'Select Your Class',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: classId,
              isExpanded: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.class_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              hint: const Text('Select a class'),
              items: assignedClasses.map((id) {
                return DropdownMenuItem<String>(
                  value: id,
                  child: Text('Class $id'),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  classScope.onClassChanged(value);
                }
              },
            ),
          ] else
            const Text(
              'No class assigned yet.',
              style: TextStyle(color: Colors.red),
            ),

          const SizedBox(height: 10),

          Text(
            classId == null
                ? '0 Students'
                : 'Class $classId  ·  ${classStudents.length} Students',
            style: Theme.of(context).textTheme.bodyMedium,
          ),

          const SizedBox(height: 18),

          LayoutBuilder(
            builder: (context, constraints) {
              const count = 3;
              final width = (constraints.maxWidth - (count - 1) * 10) / count;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: width,
                    child: TeacherStatCard(
                      label: 'Present today',
                      value: '${counts['present']}',
                      icon: Icons.check_circle_outline_rounded,
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: TeacherStatCard(
                      label: 'Absent today',
                      value: '${counts['absent']}',
                      icon: Icons.cancel_outlined,
                      color: const Color(0xFFD64545),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: TeacherStatCard(
                      label: 'Early warnings',
                      value:
                          '${MockDataService.teacherEarlyWarningCountForClass(classId)}',
                      icon: Icons.warning_amber_rounded,
                      color: const Color(0xFFE29A27),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 22),

          const TeacherSectionHeading(title: 'Classroom Tools'),
          const SizedBox(height: 10),

          _ActionCard(
            title: 'Student List',
            subtitle: classId == null
                ? 'No class assigned'
                : 'Browse and search Class $classId students',
            icon: Icons.groups_outlined,
            onTap: () => onSelectTab(1),
          ),

          _ActionCard(
            title: 'QR Scanner',
            subtitle: 'Record today’s attendance by student ID',
            icon: Icons.qr_code_scanner_rounded,
            onTap: onOpenScanner,
          ),

          _ActionCard(
            title: 'Attendance Records',
            subtitle: 'Review daily attendance and warnings',
            icon: Icons.fact_check_outlined,
            onTap: () => onSelectTab(2),
          ),

          _ActionCard(
            title: 'Add Student Results',
            subtitle: 'Enter marks and update report cards',
            icon: Icons.edit_note_rounded,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AddStudentResultsScreen(),
              ),
            ),
          ),

          _ActionCard(
            title: 'Manage Announcements',
            subtitle: 'Create and publish school notices',
            icon: Icons.campaign_outlined,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ManageAnnouncementsScreen(),
              ),
            ),
          ),

          _ActionCard(
            title: 'Messages / Chat',
            subtitle: 'Open the shared family communication entry',
            icon: Icons.chat_bubble_outline_rounded,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const ChatListScreen(currentUserRole: UserRole.teacher),
              ),
            ),
          ),

          _ActionCard(
            title: 'Teacher Profile',
            subtitle: 'View your account and class information',
            icon: Icons.person_outline_rounded,
            onTap: () => onSelectTab(4),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryTeal.withValues(alpha: 0.1),
          child: Icon(icon, color: AppTheme.primaryTeal),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
