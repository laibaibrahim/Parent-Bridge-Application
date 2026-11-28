import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../theme/app_theme.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    this.compact = false,
    this.showBrandName = true,
    this.showTagline = true,
    this.logoSize,
  });

  final bool compact;
  final bool showBrandName;
  final bool showTagline;
  final double? logoSize;

  @override
  Widget build(BuildContext context) {
    final size = logoSize ?? (compact ? 76.0 : 104.0);
    return Column(
      children: [
        Image.asset(
          'assets/images/logo.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
        if (showBrandName) ...[
          const SizedBox(height: 8),
          Text(
            'ParentBridge',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: compact ? 24 : 28),
          ),
        ],
        if (showTagline) ...[
          const SizedBox(height: 4),
          Text(
            'Stronger together, every school day.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class RoleSelector extends StatelessWidget {
  const RoleSelector({required this.role, required this.onChanged, super.key});

  final UserRole role;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<UserRole>(
      segments: const [
        ButtonSegment(
          value: UserRole.parent,
          label: Text('Parent'),
          icon: Icon(Icons.family_restroom_rounded),
        ),
        ButtonSegment(
          value: UserRole.teacher,
          label: Text('Teacher'),
          icon: Icon(Icons.school_rounded),
        ),
      ],
      selected: {role},
      onSelectionChanged: (selection) => onChanged(selection.first),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.deepNavy,
        selectedBackgroundColor: AppTheme.primaryTeal.withValues(alpha: 0.12),
        selectedForegroundColor: AppTheme.primaryTeal,
        side: const BorderSide(color: AppTheme.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class AuthFooter extends StatelessWidget {
  const AuthFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'PARENTBRIDGE SCHOOL PORTAL  •  LEARN · CONNECT · GROW',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: Color(0xFF98A2B3),
        fontSize: 10,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
