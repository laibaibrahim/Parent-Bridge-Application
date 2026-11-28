import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'teacher_widgets.dart';

class TeacherProfileScreen extends StatelessWidget {
  const TeacherProfileScreen({required this.onBackToDashboard, super.key});

  final VoidCallback onBackToDashboard;

  @override
  Widget build(BuildContext context) {
    final currentProfile = AuthService.currentProfile;
    final isDemoProfile = currentProfile == null;
    final teacher =
        currentProfile?.role == UserRole.teacher && currentProfile != null
        ? currentProfile
        : MockDataService.teacher;
    final storedFacultyId = teacher.facultyId?.trim();
    final facultyId = storedFacultyId != null && storedFacultyId.isNotEmpty
        ? storedFacultyId
        : isDemoProfile
        ? teacher.id
        : 'Not assigned';
    final classId = AuthService.teacherClassId;
    final classStudentCount = MockDataService.studentsForClass(classId).length;
    final initials = teacher.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return TeacherPageScaffold(
      title: 'Teacher Profile',
      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: [
        IconButton(
          tooltip: 'Teacher details',
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Faculty details'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(teacher.name),
                  const SizedBox(height: 8),
                  Text('Faculty ID: $facultyId'),
                  Text(
                    classId == null ? 'Teacher' : 'Teacher · Class $classId',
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
          ),
          icon: const Icon(Icons.info_outline_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: ListView(
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
        ),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Color(0xFFE0F2EF),
                    child: Text(
                      initials.isEmpty ? '?' : initials,
                      style: TextStyle(
                        color: AppTheme.primaryTeal,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    teacher.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Active Faculty',
                    style: TextStyle(
                      color: AppTheme.primaryTeal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    classId == null ? 'Teacher' : 'Teacher · Class $classId',
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F8FB),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      isDemoProfile
                          ? '8-A Homeroom  |  30 Students  |  4.9 Parent Rating'
                          : classId == null
                          ? 'No class assigned  |  $classStudentCount Students'
                          : 'Class $classId  |  $classStudentCount Students',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.deepNavy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  _ProfileDetail(
                    icon: Icons.badge_outlined,
                    label: 'Faculty ID',
                    value: facultyId,
                  ),
                  _ProfileDetail(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: teacher.email,
                  ),
                  if (teacher.phone != null)
                    _ProfileDetail(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: teacher.phone!,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const TeacherSectionHeading(title: 'Account Settings'),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.person_outline_rounded,
                  title: 'Personal information',
                  subtitle: 'Review your faculty details',
                  onTap: () => _showSetting(
                    context,
                    'Personal information',
                    'Contact the school office to update your faculty details.',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                _SettingRow(
                  icon: Icons.notifications_outlined,
                  title: 'Notification settings',
                  subtitle: 'Attendance, results and school notices',
                  onTap: () => _showSetting(
                    context,
                    'Notification settings',
                    'Teacher notification preferences are managed by the school.',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                _SettingRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Privacy & security',
                  subtitle: 'Account access and security',
                  onTap: () => _showSetting(
                    context,
                    'Privacy & security',
                    'Contact the school office if you need help with account access.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          OutlinedButton.icon(
            onPressed: () => _signOut(context),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log Out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFD64545),
              minimumSize: const Size.fromHeight(52),
              side: const BorderSide(color: Color(0xFFF0C4C4)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    try {
      await AuthService.signOut();
      if (context.mounted) {
        Navigator.of(
          context,
          rootNavigator: true,
        ).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    } on FirebaseException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Unable to sign out.')),
        );
      }
    }
  }

  void _showSetting(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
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

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppTheme.primaryTeal),
          const SizedBox(width: 10),
          Text('$label  ', style: Theme.of(context).textTheme.bodyMedium),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppTheme.primaryTeal),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}
