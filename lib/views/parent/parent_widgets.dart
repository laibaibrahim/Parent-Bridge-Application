import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';

class ParentPageScaffold extends StatelessWidget {
  const ParentPageScaffold({
    required this.title,
    required this.body,
    this.actions,
    this.leading,
    this.floatingActionButton,
    this.titleWidget,
    super.key,
  });

  final String title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget? floatingActionButton;
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: titleWidget ?? Text(title),
        leading: leading,
        automaticallyImplyLeading: leading == null,
        actions: actions,
      ),
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
    );
  }
}

class ParentSectionHeading extends StatelessWidget {
  const ParentSectionHeading({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class ParentMetricCard extends StatelessWidget {
  const ParentMetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    super.key,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppTheme.primaryTeal),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 5),
              Text(value, style: Theme.of(context).textTheme.titleLarge),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class ParentPill extends StatelessWidget {
  const ParentPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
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
      selectedColor: AppTheme.primaryTeal.withValues(alpha: 0.14),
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

class ParentEmptyState extends StatelessWidget {
  const ParentEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppTheme.primaryTeal),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class LinkedStudentMissingState extends StatelessWidget {
  const LinkedStudentMissingState({super.key});

  @override
  Widget build(BuildContext context) {
    final studentId = AuthService.currentProfile?.studentId?.trim();
    if (studentId != null &&
        studentId.isNotEmpty &&
        FirestoreService.instance.statusFor('students') ==
            FirestoreCollectionStatus.loading) {
      return const ParentEmptyState(
        icon: Icons.hourglass_empty_rounded,
        title: 'Loading linked student',
        message: 'Student information is being loaded from the school.',
      );
    }
    if (studentId != null &&
        studentId.isNotEmpty &&
        FirestoreService.instance.statusFor('students') ==
            FirestoreCollectionStatus.error) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FirestoreStatusPanel(collection: 'students'),
          ParentEmptyState(
            icon: Icons.person_search_outlined,
            title: 'Linked student unavailable',
            message: AuthService.missingStudentMessage,
          ),
        ],
      );
    }
    return ParentEmptyState(
      icon: Icons.person_search_outlined,
      title: 'Linked student unavailable',
      message: AuthService.missingStudentMessage,
    );
  }
}
