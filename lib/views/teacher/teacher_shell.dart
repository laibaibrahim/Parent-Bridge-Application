import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../services/teacher_class_scope.dart';
import '../chat/chat_list_screen.dart';
import 'attendance_records_screen.dart';
import 'qr_scanner_screen.dart';
import 'student_list_screen.dart';
import 'teacher_dashboard_screen.dart';
import 'teacher_profile_screen.dart';

class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key});

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  static const _tabCount = 5;

  final _navigatorKeys = List.generate(
    _tabCount,
    (_) => GlobalKey<NavigatorState>(),
  );

  int _selectedIndex = 0;

  late final List<String> _assignedClassIds;
  String? _selectedClassId;

  @override
  void initState() {
    super.initState();

    final classId = AuthService.teacherClassId;
    _assignedClassIds = classId == null ? [] : [classId];
    _selectedClassId = classId;
  }

  void _changeClass(String classId) {
    if (!_assignedClassIds.contains(classId)) return;

    setState(() {
      _selectedClassId = classId;
    });
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _tabCount) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  void _openScanner({String? studentId}) {
    setState(() {
      _selectedIndex = 2;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigatorKeys[2].currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => QrScannerScreen(initialStudentId: studentId),
        ),
      );
    });
  }

  Widget _tabRoot(int index) {
    switch (index) {
      case 0:
        return TeacherDashboardScreen(
          onSelectTab: _selectTab,
          onOpenScanner: _openScanner,
        );

      case 1:
        return StudentListScreen(
          onOpenScanner: _openScanner,
          onBackToDashboard: () => _selectTab(0),
        );

      case 2:
        return AttendanceRecordsScreen(
          onBackToDashboard: () => _selectTab(0),
          onOpenScanner: _openScanner,
        );

      case 3:
        return ChatListScreen(
          currentUserRole: UserRole.teacher,
          onBackToHome: () => _selectTab(0),
        );

      case 4:
        return TeacherProfileScreen(onBackToDashboard: () => _selectTab(0));

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeacherClassScope(
      selectedClassId: _selectedClassId,
      assignedClassIds: _assignedClassIds,
      onClassChanged: _changeClass,
      child: Scaffold(
        body: IndexedStack(
          index: _selectedIndex,
          children: List.generate(
            _tabCount,
            (index) => Navigator(
              key: _navigatorKeys[index],
              onGenerateRoute: (settings) => MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => _tabRoot(index),
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups_rounded),
              label: 'Students',
            ),
            NavigationDestination(
              icon: Icon(Icons.fact_check_outlined),
              selectedIcon: Icon(Icons.fact_check_rounded),
              label: 'Attendance',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
