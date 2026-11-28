
import 'package:flutter/material.dart';

import '../../models/student.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../../services/teacher_class_scope.dart';
import '../theme/app_theme.dart';
import 'add_student_results_screen.dart';
import 'teacher_widgets.dart';

class StudentListScreen extends StatefulWidget {
  const StudentListScreen({
    required this.onOpenScanner,
    required this.onBackToDashboard,
    super.key,
  });

  final void Function({String? studentId}) onOpenScanner;
  final VoidCallback onBackToDashboard;

  @override
  State<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  final _searchController = TextEditingController();
  String _selectedFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);

    final classScope = TeacherClassScope.of(context);
    final classId = classScope.selectedClassId;
    final assignedClasses = classScope.assignedClassIds;

    final classStudents = MockDataService.studentsForClass(classId);

    final students = classStudents.where((student) {
      final query = _searchController.text.trim().toLowerCase();

      final matchesSearch =
          query.isEmpty ||
          student.name.toLowerCase().contains(query) ||
          student.id.toLowerCase().contains(query);

      final record = MockDataService.attendanceForStudent(student.id);
      final isPresent = record?.isPresent ?? false;

      final matchesFilter = switch (_selectedFilter) {
        'Present' => isPresent,
        'Absent' => !isPresent,
        _ => true,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    final counts = MockDataService.attendanceCountsForToday(
      classId: classId,
    );

    final present = counts['present'] ?? 0;
    final absent = counts['absent'] ?? 0;

    final rate = classStudents.isEmpty
        ? 0
        : (present / classStudents.length * 100).round();

    return TeacherPageScaffold(
      title: 'Student List',

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createStudent(classId),
        backgroundColor: AppTheme.primaryTeal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Student'),
      ),

      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: widget.onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),

      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 16),
          child: Icon(
            Icons.groups_outlined,
            color: AppTheme.primaryTeal,
          ),
        ),
      ],

      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
              children: [
                // Shared class selection
                if (assignedClasses.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: classId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Class',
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
                  const Text(
                    'No class assigned to this teacher.',
                    style: TextStyle(color: Colors.red),
                  ),

                const SizedBox(height: 13),

                Row(
                  children: [
                    Expanded(
                      child: _StudentStat(
                        label: 'Present',
                        value: '$present',
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StudentStat(
                        label: 'Absent',
                        value: '$absent',
                        color: const Color(0xFFD64545),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StudentStat(
                        label: 'Rate',
                        value: '$rate%',
                        color: AppTheme.deepNavy,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search name or student ID',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),

                const SizedBox(height: 10),

                Wrap(
                  spacing: 8,
                  children: ['All', 'Present', 'Absent']
                      .map(
                        (filter) => TeacherFilterPill(
                          label: filter,
                          selected: _selectedFilter == filter,
                          onTap: () {
                            setState(() {
                              _selectedFilter = filter;
                            });
                          },
                        ),
                      )
                      .toList(),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => widget.onOpenScanner(),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('QR Scanner'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openResults(context),
                        icon: const Icon(Icons.edit_note_rounded),
                        label: const Text('Add Results'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                if (students.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      classId == null
                          ? 'No class is assigned to this teacher account.'
                          : 'No students match this search.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ...students.map(
                    (student) => _StudentCard(
                      student: student,
                      onTap: () => _showStudentDetails(
                        context,
                        student,
                      ),
                      onScan: () {
                        widget.onOpenScanner(
                          studentId: student.id,
                        );
                      },
                      onAddResult: () {
                        _openResults(
                          context,
                          studentId: student.id,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openResults(BuildContext context, {String? studentId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddStudentResultsScreen(
          initialStudentId: studentId,
        ),
      ),
    );
  }

  Future<void> _createStudent(String? classId) async {
    if (classId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Assign a class before adding students.'),
        ),
      );
      return;
    }

    final student = await showDialog<Student>(
      context: context,
      builder: (_) => _CreateStudentDialog(
        classId: classId,
      ),
    );

    if (student != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${student.name} (${student.id}) added to Class $classId.',
          ),
        ),
      );
    }
  }

  void _showStudentDetails(BuildContext context, Student student) {
    final record = MockDataService.attendanceForStudent(student.id);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              student.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text('${student.id}  ·  ${student.className}'),
            const SizedBox(height: 12),
            Text(
              'Today: ${record == null
                  ? 'Not marked'
                  : record.isPresent
                  ? 'Present'
                  : 'Absent'}',
            ),
            Text(
              'Attendance: ${student.attendancePercentage.toStringAsFixed(0)}%  ·  Average: ${student.averageScore.toStringAsFixed(0)}%',
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentStat extends StatelessWidget {
  const _StudentStat({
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
          horizontal: 4,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.student,
    required this.onTap,
    required this.onScan,
    required this.onAddResult,
  });

  final Student student;
  final VoidCallback onTap;
  final VoidCallback onScan;
  final VoidCallback onAddResult;

  @override
  Widget build(BuildContext context) {
    final attendance = MockDataService.attendanceForStudent(
      student.id,
    );

    final isPresent = attendance?.isPresent ?? false;
    final isWarning = student.attendancePercentage < 75;

    final badgeColor = isPresent
        ? AppTheme.primaryTeal
        : const Color(0xFFD64545);

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 10, 8, 8),
        child: Column(
          children: [
            ListTile(
              onTap: onTap,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: AppTheme.primaryTeal.withValues(
                  alpha: 0.1,
                ),
                child: Text(
                  student.name
                      .split(' ')
                      .map((part) => part[0])
                      .take(2)
                      .join(),
                  style: const TextStyle(
                    color: AppTheme.primaryTeal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(student.name),
              subtitle: Text(
                '${student.id}  ·  Roll ${student.rollNumber}',
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isPresent ? 'Present' : 'Absent',
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isWarning)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text(
                        'Warning',
                        style: TextStyle(
                          color: Color(0xFFE29A27),
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  '${student.attendancePercentage.toStringAsFixed(0)}% attendance',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Scan ${student.id}',
                  onPressed: onScan,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  color: AppTheme.primaryTeal,
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: 'Add result for ${student.name}',
                  onPressed: onAddResult,
                  icon: const Icon(Icons.edit_note_rounded),
                  color: AppTheme.deepNavy,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateStudentDialog extends StatefulWidget {
  const _CreateStudentDialog({
    required this.classId,
  });

  final String classId;

  @override
  State<_CreateStudentDialog> createState() =>
      _CreateStudentDialogState();
}

class _CreateStudentDialogState extends State<_CreateStudentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _rollController = TextEditingController();
  final _idController = TextEditingController();

  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _rollController.dispose();
    _idController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add student · ${widget.classId}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Student name',
                ),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rollController,
                decoration: const InputDecoration(
                  labelText: 'Roll number',
                ),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _idController,
                decoration: const InputDecoration(
                  labelText: 'Student ID (optional)',
                  hintText: 'Leave blank to auto-suggest',
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Class: ${widget.classId}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: Text(
            _isSaving ? 'Saving...' : 'Add Student',
          ),
        ),
      ],
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }

    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final student = await FirestoreService.instance.createStudent(
        name: _nameController.text,
        rollNumber: _rollController.text,
        classId: widget.classId,
        studentId: _idController.text,
      );

      if (mounted) {
        Navigator.pop(context, student);
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
}
