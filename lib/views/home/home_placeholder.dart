import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';

class HomePlaceholder extends StatelessWidget {
  const HomePlaceholder({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final isParent = role == UserRole.parent;
    final currentProfile = AuthService.currentProfile;
    final profile = currentProfile?.role == role && currentProfile != null
        ? currentProfile
        : isParent
        ? MockDataService.parent
        : MockDataService.teacher;
    final student = AuthService.currentStudent;
    final classId = AuthService.teacherClassId;
    final subtitle = isParent
        ? student == null
              ? AuthService.missingStudentMessage
              : '${student.name} · ${student.className}'
        : classId == null
        ? 'No class assigned'
        : 'Class $classId · ${MockDataService.studentsForClass(classId).length} students';

    return Scaffold(
      appBar: AppBar(
        title: const Text.rich(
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
          TextButton.icon(
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              '/login',
              (route) => false,
            ),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log Out'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: AppTheme.primaryTeal.withValues(
                        alpha: 0.1,
                      ),
                      child: Icon(
                        isParent
                            ? Icons.family_restroom_rounded
                            : Icons.school_rounded,
                        color: AppTheme.primaryTeal,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Welcome, ${profile.name}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Your Phase 1 ${isParent ? 'parent' : 'teacher'} portal is ready.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pushNamedAndRemoveUntil(
                        context,
                        '/login',
                        (route) => false,
                      ),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Log Out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ParentHomePlaceholder extends StatelessWidget {
  const ParentHomePlaceholder({super.key});

  @override
  Widget build(BuildContext context) =>
      const HomePlaceholder(role: UserRole.parent);
}

class TeacherHomePlaceholder extends StatelessWidget {
  const TeacherHomePlaceholder({super.key});

  @override
  Widget build(BuildContext context) =>
      const HomePlaceholder(role: UserRole.teacher);
}
