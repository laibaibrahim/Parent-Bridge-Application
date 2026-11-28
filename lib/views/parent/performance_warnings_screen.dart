import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/attendance_record.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'parent_widgets.dart';

class PerformanceWarningsScreen extends StatelessWidget {
  const PerformanceWarningsScreen({required this.onSelectTab, super.key});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final attendance = student?.attendancePercentage ?? 0;
    final lowScoreResults = MockDataService.subjectResults
        .where(
          (result) =>
              student != null &&
              result.studentId == student.id &&
              result.percentage < 70,
        )
        .toList();
    final attendanceWarning = attendance < 75;
    final studentAttendance = student == null
        ? <AttendanceRecord>[]
        : MockDataService.attendanceRecordsForStudent(student.id);
    final attendanceByMonth = <DateTime, List<AttendanceRecord>>{};
    for (final record in studentAttendance) {
      final month = DateTime(record.date.year, record.date.month);
      attendanceByMonth.putIfAbsent(month, () => []).add(record);
    }
    final attendanceMonths = attendanceByMonth.keys.toList()..sort();
    final chartLabels = [...attendanceMonths.map(_monthLabel), 'T1', 'T2'];
    final attendanceSpots = [
      for (final (index, month) in attendanceMonths.indexed)
        FlSpot(
          index.toDouble(),
          attendanceByMonth[month]!.where((record) => record.isPresent).length /
              attendanceByMonth[month]!.length *
              100,
        ),
    ];
    final academicSpots = <FlSpot>[];
    for (final (index, term) in ['Term 1', 'Term 2'].indexed) {
      final results = MockDataService.subjectResults
          .where(
            (result) => result.studentId == student?.id && result.term == term,
          )
          .toList();
      if (results.isEmpty) continue;
      academicSpots.add(
        FlSpot(
          (attendanceMonths.length + index).toDouble(),
          results.fold<double>(0, (sum, result) => sum + result.percentage) /
              results.length,
        ),
      );
    }

    return ParentPageScaffold(
      title: 'Performance & Warnings',
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const FirestoreStatusPanel(collection: 'attendance_records'),
                const FirestoreStatusPanel(collection: 'results'),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Academic & Attendance Trends',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 230,
                          child: chartLabels.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No attendance or result trends yet.',
                                  ),
                                )
                              : LineChart(
                                  LineChartData(
                                    minY: 0,
                                    maxY: 100,
                                    gridData: FlGridData(
                                      show: true,
                                      drawVerticalLine: false,
                                      horizontalInterval: 25,
                                      getDrawingHorizontalLine: (value) =>
                                          FlLine(
                                            color: AppTheme.border,
                                            strokeWidth: 1,
                                          ),
                                    ),
                                    borderData: FlBorderData(show: false),
                                    titlesData: FlTitlesData(
                                      topTitles: const AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: false,
                                        ),
                                      ),
                                      rightTitles: const AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: false,
                                        ),
                                      ),
                                      leftTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          reservedSize: 32,
                                          interval: 25,
                                          getTitlesWidget: (value, meta) =>
                                              Text(
                                                '${value.toInt()}%',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: Color(0xFF98A2B3),
                                                ),
                                              ),
                                        ),
                                      ),
                                      bottomTitles: AxisTitles(
                                        sideTitles: SideTitles(
                                          showTitles: true,
                                          getTitlesWidget: (value, meta) {
                                            final index = value.toInt();
                                            if (index < 0 ||
                                                index >= chartLabels.length) {
                                              return const SizedBox.shrink();
                                            }
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8,
                                              ),
                                              child: Text(
                                                chartLabels[index],
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF667085),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    lineBarsData: [
                                      if (academicSpots.isNotEmpty)
                                        _trendLine(
                                          academicSpots,
                                          AppTheme.primaryTeal,
                                        ),
                                      if (attendanceSpots.isNotEmpty)
                                        _trendLine(
                                          attendanceSpots,
                                          const Color(0xFF7C8DB5),
                                        ),
                                    ],
                                  ),
                                ),
                        ),
                        Wrap(
                          spacing: 18,
                          children: [
                            if (academicSpots.isNotEmpty)
                              const _TrendLegend(
                                color: AppTheme.primaryTeal,
                                label: 'Academic',
                              ),
                            if (attendanceSpots.isNotEmpty)
                              const _TrendLegend(
                                color: Color(0xFF7C8DB5),
                                label: 'Attendance',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const ParentSectionHeading(title: 'Early Warning Rules'),
                const SizedBox(height: 8),
                if (attendanceWarning)
                  _WarningCard(
                    icon: Icons.fact_check_outlined,
                    title: 'Attendance below 75%',
                    message:
                        'Current attendance is ${attendance.toStringAsFixed(0)}%. Review the attendance record and contact the school if needed.',
                    actionLabel: 'Open Attendance',
                    onTap: () => _openTab(context, 1),
                    severityColor: const Color(0xFFD64545),
                  )
                else
                  _WarningCard(
                    icon: Icons.verified_outlined,
                    title: 'Attendance is in the safe zone',
                    message:
                        '${attendance.toStringAsFixed(0)}% attendance is above the 75% early-warning threshold.',
                    actionLabel: 'View Attendance',
                    onTap: () => _openTab(context, 1),
                    severityColor: AppTheme.primaryTeal,
                  ),
                if (lowScoreResults.isEmpty)
                  _WarningCard(
                    icon: Icons.auto_graph_rounded,
                    title: 'No low-score alerts',
                    message: 'No subject result is below the 70% follow-up threshold.',
                    actionLabel: 'View Results',
                    onTap: () => _openTab(context, 2),
                    severityColor: AppTheme.primaryTeal,
                  )
                else
                  ...lowScoreResults.map(
                    (result) => _WarningCard(
                      icon: Icons.school_outlined,
                      title: '${result.subject} needs support',
                      message:
                          '${result.score.toInt()}% is below the 70% academic follow-up threshold. Consider a revision plan with the teacher.',
                      actionLabel: 'Open Results',
                      onTap: () => _openTab(context, 2),
                      severityColor: const Color(0xFFE29A27),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Alerts are based on the school’s attendance and assessment thresholds.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  LineChartBarData _trendLine(List<FlSpot> spots, Color color) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 3,
      dotData: const FlDotData(show: true),
    );
  }

  String _monthLabel(DateTime month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month.month - 1];
  }

  void _openTab(BuildContext context, int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    onSelectTab(index);
  }
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onTap,
    required this.severityColor,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onTap;
  final Color severityColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: severityColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(message, style: Theme.of(context).textTheme.bodyMedium),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendLegend extends StatelessWidget {
  const _TrendLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 3, color: color),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
