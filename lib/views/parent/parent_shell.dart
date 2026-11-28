import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import 'attendance_overview_screen.dart';
import 'parent_dashboard_screen.dart';
import 'parent_profile_screen.dart';
import 'results_grades_screen.dart';
import '../chat/chat_list_screen.dart';

class ParentShell extends StatefulWidget {
  const ParentShell({super.key});

  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
  static const _tabCount = 5;
  final _navigatorKeys = List.generate(
    _tabCount,
    (_) => GlobalKey<NavigatorState>(),
  );
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (index < 0 || index >= _tabCount) return;
    setState(() => _selectedIndex = index);
  }

  Widget _tabRoot(int index) {
    switch (index) {
      case 0:
        return ParentDashboardScreen(onSelectTab: _selectTab);
      case 1:
        return AttendanceOverviewScreen(onBackToDashboard: () => _selectTab(0));
      case 2:
        return ResultsGradesScreen(onBackToDashboard: () => _selectTab(0));
      case 3:
        return ChatListScreen(
          currentUserRole: UserRole.parent,
          onBackToHome: () => _selectTab(0),
        );
      case 4:
        return ParentProfileScreen(onBackToDashboard: () => _selectTab(0));
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check_rounded),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Results',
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
    );
  }
}
