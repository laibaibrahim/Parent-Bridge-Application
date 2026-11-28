
import 'package:flutter/material.dart';

import '../../models/attendance_record.dart';
import '../../models/student.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../../services/teacher_class_scope.dart';
import '../theme/app_theme.dart';
import '../shared/firestore_status_panel.dart';
import 'teacher_widgets.dart';

class AttendanceRecordsScreen extends StatefulWidget {
  const AttendanceRecordsScreen({
    required this.onBackToDashboard,
    required this.onOpenScanner,
    super.key,
  });

  final VoidCallback onBackToDashboard;
  final VoidCallback onOpenScanner;

  @override
  State<AttendanceRecordsScreen> createState() =>
      _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState
    extends State<AttendanceRecordsScreen> {
  late DateTime _selectedDate;
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);

    final classScope = TeacherClassScope.of(context);
    final classId = classScope.selectedClassId;
    final assignedClasses = classScope.assignedClassIds;

    final classStudents = MockDataService.studentsForClass(classId);

    final students = classStudents.where((student) {
      final record = MockDataService.attendanceForStudent(
        student.id,
        date: _selectedDate,
      );

      final isWarning = student.attendancePercentage < 75;

      return switch (_selectedFilter) {
        'Present' => record?.status == AttendanceStatus.present,
        'Absent' => record?.status == AttendanceStatus.absent,
        'Late' => record?.status == AttendanceStatus.late,
        'Warning' => isWarning,
        _ => record != null || _isToday(_selectedDate),
      };
    }).toList()
      ..sort((a, b) => a.rollNumber.compareTo(b.rollNumber));

    final presentCount = classStudents.where((student) {
      final status = MockDataService.attendanceForStudent(
        student.id,
        date: _selectedDate,
      )?.status;

      return status == AttendanceStatus.present ||
          status == AttendanceStatus.late;
    }).length;

    final absentCount = classStudents.where((student) {
      final status = MockDataService.attendanceForStudent(
        student.id,
        date: _selectedDate,
      )?.status;

      return status == AttendanceStatus.absent;
    }).length;

    return TeacherPageScaffold(
      title: 'Attendance Records',

      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: widget.onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),

      actions: [
        IconButton(
          tooltip: 'Scan QR code',
          onPressed: widget.onOpenScanner,
          icon: const Icon(Icons.qr_code_scanner_rounded),
        ),
      ],

      body: ListView(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
          12,
          MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
          24,
        ),
        children: [
          const FirestoreStatusPanel(
            collection: 'attendance_records',
          ),

          // Shared class selection
          if (assignedClasses.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: classId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select Class',
                prefixIcon: Icon(Icons.school_outlined),
              ),
              items: assignedClasses.map((id) {
                return DropdownMenuItem<String>(
                  value: id,
                  child: Text('Grade $id'),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  classScope.onClassChanged(value);
                }
              },
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No class is assigned to this teacher account.',
                style: TextStyle(color: Colors.red),
              ),
            ),

          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
                  const count = 3;
              final width =
                  (constraints.maxWidth - (count - 1) * 9) / count;
              return Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  SizedBox(
                    width: width,
                    child: _AttendanceSummary(
                      label: 'Present',
                      value: '$presentCount',
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AttendanceSummary(
                      label: 'Absent',
                      value: '$absentCount',
                      color: const Color(0xFFD64545),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AttendanceSummary(
                      label: 'Warnings',
                      value:
                          '${MockDataService.teacherEarlyWarningCountForClass(classId)}',
                      color: const Color(0xFFE29A27),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          OutlinedButton.icon(
            onPressed: _chooseDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              'Date: ${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
            ),
          ),

          const SizedBox(height: 8),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Present', 'Absent', 'Late', 'Warning']
                  .map(
                    (filter) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TeacherFilterPill(
                        label: filter,
                        selected: _selectedFilter == filter,
                        onTap: () {
                          setState(() {
                            _selectedFilter = filter;
                          });
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),

          const SizedBox(height: 12),

          if (classId == null)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'No class is assigned to this teacher account.',
                textAlign: TextAlign.center,
              ),
            )
          else if (students.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'No attendance records match this date and filter.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ...students.map((student) {
              final record = MockDataService.attendanceForStudent(
                student.id,
                date: _selectedDate,
              );

              return _AttendanceRecordCard(
                student: student,
                record: record,
                isWarning: student.attendancePercentage < 75,
                onStatusChanged: (status) {
                  _updateAttendance(student, status);
                },
              );
            }),
        ],
      ),
    );
  }

  Future<void> _chooseDate() async {
    final today = DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today)
          ? today
          : _selectedDate,
      firstDate: DateTime(today.year - 1),
      lastDate: today,
    );

    if (selected == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime(
        selected.year,
        selected.month,
        selected.day,
      );
    });
  }

  bool _isToday(DateTime date) {
    final today = DateTime.now();

    return date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
  }

  Future<void> _updateAttendance(
    Student student,
    AttendanceStatus status,
  ) async {
    try {
      await FirestoreService.instance.saveAttendanceRecord(
        AttendanceRecord(
          studentId: student.id,
          classId: student.classId,
          date: _selectedDate,
          status: status,
          timestamp: DateTime.now(),
          markedBy: AuthService.currentProfile?.id,
          note: 'Updated manually',
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${student.name}: ${status.name}'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update attendance: $error'),
        ),
      );
    }
  }
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({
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
        padding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 7,
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: color,
              ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceRecordCard extends StatelessWidget {
  const _AttendanceRecordCard({
    required this.student,
    required this.record,
    required this.isWarning,
    required this.onStatusChanged,
  });

  final Student student;
  final AttendanceRecord? record;
  final bool isWarning;
  final ValueChanged<AttendanceStatus> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final attendanceStatus = record?.status;

    final statusColor = record == null
        ? const Color(0xFF667085)
        : attendanceStatus == AttendanceStatus.present
        ? AppTheme.primaryTeal
        : attendanceStatus == AttendanceStatus.late
        ? const Color(0xFFE29A27)
        : const Color(0xFFD64545);

    final status = record == null
        ? 'Not marked'
        : attendanceStatus!.name[0].toUpperCase() +
              attendanceStatus.name.substring(1);

    final date = record?.date;

    final recordDate = date == null
        ? 'No record'
        : '${date.day}/${date.month}/${date.year}';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.1),
          child: Icon(
            isWarning
                ? Icons.warning_amber_rounded
                : Icons.person_outline,
            color: isWarning
                ? const Color(0xFFE29A27)
                : statusColor,
          ),
        ),
        title: Text(student.name),
        subtitle: Text(
          '${student.id}  ·  $recordDate  ·  ${student.attendancePercentage.toStringAsFixed(0)}% attendance${isWarning ? '  ·  Warning' : ''}',
        ),
        trailing: PopupMenuButton<AttendanceStatus>(
          tooltip: 'Edit attendance status',
          onSelected: onStatusChanged,
          itemBuilder: (context) => AttendanceStatus.values
              .map(
                (status) => PopupMenuItem(
                  value: status,
                  child: Text(
                    status.name[0].toUpperCase() +
                        status.name.substring(1),
                  ),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: statusColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
