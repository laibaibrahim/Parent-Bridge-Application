import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'parent_widgets.dart';

enum _AttendanceStatus { present, absent, leave }

class MonthlyAttendanceScreen extends StatefulWidget {
  const MonthlyAttendanceScreen({super.key});

  @override
  State<MonthlyAttendanceScreen> createState() =>
      _MonthlyAttendanceScreenState();
}

class _MonthlyAttendanceScreenState extends State<MonthlyAttendanceScreen> {
  late DateTime _selectedMonth;

  List<DateTime> get _availableMonths {
    final now = DateTime.now();
    return List.generate(6, (index) => DateTime(now.year, now.month - index));
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final daysInMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      0,
    ).day;
    final firstWeekday =
        DateTime(_selectedMonth.year, _selectedMonth.month, 1).weekday - 1;
    final dayStatuses = List.generate(
      daysInMonth,
      (index) => _statusForDay(index + 1),
    );
    final presentCount = dayStatuses
        .where((status) => status == _AttendanceStatus.present)
        .length;
    final absentCount = dayStatuses
        .where((status) => status == _AttendanceStatus.absent)
        .length;
    final leaveCount = dayStatuses
        .where((status) => status == _AttendanceStatus.leave)
        .length;

    return ParentPageScaffold(
      title: 'Monthly Attendance',
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              ),
              children: [
                const FirestoreStatusPanel(collection: 'attendance_records'),
                DropdownButtonFormField<DateTime>(
                  initialValue: _selectedMonth,
                  decoration: const InputDecoration(
                    labelText: 'Select month',
                    prefixIcon: Icon(Icons.calendar_month_outlined),
                  ),
                  items: _availableMonths
                      .map(
                        (month) => DropdownMenuItem(
                          value: month,
                          child: Text(_monthName(month)),
                        ),
                      )
                      .toList(),
                  onChanged: (month) {
                    if (month != null) setState(() => _selectedMonth = month);
                  },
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
                          child: _MonthCount(
                            label: 'Present',
                            value: presentCount,
                            color: AppTheme.primaryTeal,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _MonthCount(
                            label: 'Absent',
                            value: absentCount,
                            color: const Color(0xFFD64545),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: _MonthCount(
                            label: 'Leave',
                            value: leaveCount,
                            color: const Color(0xFFE29A27),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                    child: Column(
                      children: [
                        Text(
                          _monthName(_selectedMonth),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                              .map(
                                (day) => Expanded(
                                  child: Center(
                                    child: Text(
                                      day,
                                      style: const TextStyle(
                                        color: Color(0xFF667085),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 8),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: firstWeekday + daysInMonth,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 7,
                                mainAxisSpacing: 7,
                                crossAxisSpacing: 4,
                              ),
                          itemBuilder: (context, index) {
                            if (index < firstWeekday) {
                              return const SizedBox.shrink();
                            }
                            final day = index - firstWeekday + 1;
                            return _CalendarDay(
                              day: day,
                              status: dayStatuses[day - 1],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _CalendarLegend(
                      label: 'Present',
                      color: AppTheme.primaryTeal,
                    ),
                    _CalendarLegend(label: 'Absent', color: Color(0xFFD64545)),
                    _CalendarLegend(label: 'Leave', color: Color(0xFFE29A27)),
                    _CalendarLegend(
                      label: 'No school',
                      color: Color(0xFFE8ECF0),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  _AttendanceStatus? _statusForDay(int day) {
    final date = DateTime(_selectedMonth.year, _selectedMonth.month, day);
    if (date.weekday > DateTime.friday) return null;

    final today = DateTime.now();
    if (date.isAfter(DateTime(today.year, today.month, today.day))) return null;
    final student = AuthService.currentStudent;
    if (student == null) return null;
    final record = MockDataService.attendanceForStudent(student.id, date: date);
    if (record == null) return null;
    return record.isPresent
        ? _AttendanceStatus.present
        : _AttendanceStatus.absent;
  }

  String _monthName(DateTime date) {
    const monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${monthNames[date.month - 1]} ${date.year}';
  }
}

class _MonthCount extends StatelessWidget {
  const _MonthCount({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        child: Column(
          children: [
            Text(
              '$value',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({required this.day, required this.status});

  final int day;
  final _AttendanceStatus? status;

  @override
  Widget build(BuildContext context) {
    final background = switch (status) {
      _AttendanceStatus.present => AppTheme.primaryTeal,
      _AttendanceStatus.absent => const Color(0xFFD64545),
      _AttendanceStatus.leave => const Color(0xFFE29A27),
      null => const Color(0xFFE8ECF0),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final diameter = constraints.maxWidth;
        return Center(
          child: Container(
            width: diameter,
            height: diameter,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$day',
              style: TextStyle(
                color: status == null ? AppTheme.deepNavy : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
