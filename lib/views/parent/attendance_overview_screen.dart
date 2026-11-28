import 'package:flutter/material.dart';

import '../../models/attendance_record.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'monthly_attendance_screen.dart';
import 'parent_widgets.dart';

class AttendanceOverviewScreen extends StatelessWidget {
  const AttendanceOverviewScreen({required this.onBackToDashboard, super.key});

  final VoidCallback onBackToDashboard;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final percentage = (student?.attendancePercentage ?? 0) / 100;
    final records = student == null
        ? <AttendanceRecord>[]
        : MockDataService.attendanceRecordsForStudent(student.id);
    final presentDays = records.where((record) => record.isPresent).length;
    final absentDays = records.length - presentDays;
    final workingDays = presentDays + absentDays;

    return ParentPageScaffold(
      title: 'Attendance',
      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 16),
          child: Icon(Icons.fact_check_outlined, color: AppTheme.primaryTeal),
        ),
      ],
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              ),
              children: [
                const FirestoreStatusPanel(collection: 'attendance_records'),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 18,
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          width: 164,
                          height: 164,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox.expand(
                                child: CircularProgressIndicator(
                                  value: percentage,
                                  strokeWidth: 13,
                                  strokeCap: StrokeCap.round,
                                  backgroundColor: const Color(0xFFE7EEEF),
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${(percentage * 100).round()}%',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineLarge
                                        ?.copyWith(fontSize: 34),
                                  ),
                                  Text(
                                    'Present',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${student.name} · ${student.className}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 360;
                    final count = compact ? 2 : 3;
                    final width =
                        (constraints.maxWidth - (count - 1) * 10) / count;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: width,
                          child: _AttendanceStat(
                            label: 'Present',
                            value: '$presentDays',
                            color: AppTheme.primaryTeal,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _AttendanceStat(
                            label: 'Absent',
                            value: '$absentDays',
                            color: const Color(0xFFD64545),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _AttendanceStat(
                            label: 'Working Days',
                            value: '$workingDays',
                            color: AppTheme.deepNavy,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.shield_outlined,
                                  color: AppTheme.primaryTeal,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Attendance safe zone',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                            const Text(
                              '75% minimum',
                              style: TextStyle(
                                color: AppTheme.primaryTeal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final markerLeft = constraints.maxWidth * 0.75;
                            return SizedBox(
                              height: 24,
                              child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: percentage,
                                      minHeight: 10,
                                      backgroundColor: const Color(0xFFE7EEEF),
                                      color: percentage < 0.75
                                          ? const Color(0xFFD64545)
                                          : AppTheme.primaryTeal,
                                    ),
                                  ),
                                  Positioned(
                                    left: markerLeft,
                                    child: Container(
                                      width: 2,
                                      height: 22,
                                      color: AppTheme.deepNavy,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 7),
                        Text(
                          percentage < 0.75
                              ? 'Attendance is below the school safe-zone threshold.'
                              : '${student.name.split(' ').first} is above the 75% early-warning threshold.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2EF),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                    title: const Text('Monthly Attendance'),
                    subtitle: const Text('View the calendar and daily records'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MonthlyAttendanceScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _AttendanceStat extends StatelessWidget {
  const _AttendanceStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
