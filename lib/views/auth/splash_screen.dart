import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'auth_components.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), () async {
      if (mounted) {
        final profile = await AuthService.restoreSession();
        if (!mounted) return;
        Navigator.pushReplacementNamed(
          context,
          profile == null
              ? '/login'
              : profile.role == UserRole.parent
              ? '/parent-home'
              : '/teacher-home',
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Spacer(),
              const BrandHeader(logoSize: 164),
              const SizedBox(height: 26),
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Spacer(),
              const AuthFooter(),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
