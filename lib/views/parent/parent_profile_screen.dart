import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'child_profile_screen.dart';
import 'parent_widgets.dart';

class ParentProfileScreen extends StatelessWidget {
  const ParentProfileScreen({required this.onBackToDashboard, super.key});

  final VoidCallback onBackToDashboard;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final currentProfile = AuthService.currentProfile;
    final parent =
        currentProfile?.role == UserRole.parent && currentProfile != null
        ? currentProfile
        : MockDataService.parent;
    final student = AuthService.currentStudent;
    final initials = parent.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return ParentPageScaffold(
      title: 'Parent Profile',
      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 16),
          child: Icon(
            Icons.person_outline_rounded,
            color: AppTheme.primaryTeal,
          ),
        ),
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
                    radius: 38,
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
                    parent.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    parent.title,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  _ProfileDetail(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: parent.email,
                  ),
                  if (parent.phone != null)
                    _ProfileDetail(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: parent.phone!,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const ParentSectionHeading(title: 'Linked Child'),
          const SizedBox(height: 8),
          if (student == null)
            const LinkedStudentMissingState()
          else
            Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE0F2EF),
                child: Icon(Icons.person_rounded, color: AppTheme.primaryTeal),
              ),
              title: Text(student.name),
              subtitle: Text('${student.className} • ${student.id}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ChildProfileScreen(),
                ),
              ),
            ),
            ),
          const SizedBox(height: 18),
          const ParentSectionHeading(title: 'Account Settings'),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Personal information',
                  subtitle: 'Review your contact details',
                  onTap: () => _showSettingInfo(
                    context,
                    'Personal information',
                    'Contact the school office to update your account details.',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                _SettingRow(
                  icon: Icons.notifications_outlined,
                  title: 'Notification preferences',
                  subtitle: 'Choose school alerts you receive',
                  onTap: () => _showSettingInfo(
                    context,
                    'Notification preferences',
                    'Notification preference controls will be available with account settings.',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                _SettingRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Privacy & security',
                  subtitle: 'Account access and security',
                  onTap: () => _showSettingInfo(
                    context,
                    'Privacy & security',
                    'Your school account is protected. Contact the school office for account support.',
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

  void _showSettingInfo(BuildContext context, String title, String message) {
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
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.end,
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
