
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/subject_result.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../../services/teacher_class_scope.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'teacher_widgets.dart';

class AddStudentResultsScreen extends StatefulWidget {
  const AddStudentResultsScreen({
    this.initialStudentId,
    super.key,
  });

  final String? initialStudentId;

  @override
  State<AddStudentResultsScreen> createState() =>
      _AddStudentResultsScreenState();
}

class _AddStudentResultsScreenState
    extends State<AddStudentResultsScreen> {
  static const _subjects = [
    'Mathematics',
    'Science',
    'English',
    'Urdu',
    'Islamiyat',
    'Social Studies',
  ];

  static const _terms = ['Term 1', 'Term 2'];

  final _formKey = GlobalKey<FormState>();
  final _marksController = TextEditingController();

  String? _studentId;
  String _subject = _subjects.first;
  String _term = _terms.first;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _studentId = widget.initialStudentId;
  }

  @override
  void dispose() {
    _marksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);

    final classScope = TeacherClassScope.of(context);
    final classId = classScope.selectedClassId;
    final assignedClasses = classScope.assignedClassIds;

    final classStudents = MockDataService.studentsForClass(classId);

    final selectedStudentId =
        classStudents.any((student) => student.id == _studentId)
        ? _studentId
        : classStudents.isEmpty
        ? null
        : classStudents.first.id;

    final score = double.tryParse(_marksController.text);

    final grade = score != null && score >= 0 && score <= 100
        ? MockDataService.gradeForScore(score)
        : null;

    return TeacherPageScaffold(
      title: 'Add Student Results',
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
          ),
          children: [
            const FirestoreStatusPanel(
              collection: 'results',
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
                    setState(() {
                      _studentId = null;
                    });
                  }
                },
              )
            else
              const Text(
                'No class is assigned to this teacher account.',
                style: TextStyle(color: Colors.red),
              ),

            const SizedBox(height: 14),

            Text(
              classId == null
                  ? 'No class is assigned to this teacher account.'
                  : 'Enter assessment marks for a Class $classId student.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),

            const SizedBox(height: 18),

            DropdownButtonFormField<String>(
              initialValue: selectedStudentId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Student',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              items: classStudents.map((student) {
                return DropdownMenuItem(
                  value: student.id,
                  child: Text(
                    '${student.name} · ${student.id}',
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (id) {
                setState(() {
                  _studentId = id;
                });
              },
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: _subject,
              decoration: const InputDecoration(
                labelText: 'Subject',
                prefixIcon: Icon(Icons.menu_book_outlined),
              ),
              items: _subjects.map((subject) {
                return DropdownMenuItem(
                  value: subject,
                  child: Text(subject),
                );
              }).toList(),
              onChanged: (subject) {
                if (subject != null) {
                  setState(() {
                    _subject = subject;
                  });
                }
              },
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: _term,
              decoration: const InputDecoration(
                labelText: 'Exam term',
                prefixIcon: Icon(Icons.calendar_month_outlined),
              ),
              items: _terms.map((term) {
                return DropdownMenuItem(
                  value: term,
                  child: Text(term),
                );
              }).toList(),
              onChanged: (term) {
                if (term != null) {
                  setState(() {
                    _term = term;
                  });
                }
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _marksController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'^\d{0,3}(\.\d{0,2})?$'),
                ),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Marks',
                hintText: 'Enter the student’s marks',
                prefixIcon: Icon(Icons.edit_note_rounded),
                suffixText: '/ 100',
              ),
              validator: _validateMarks,
            ),

            const SizedBox(height: 14),

            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: AppTheme.primaryTeal,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Calculated grade'),
                    ),
                    Text(
                      grade ?? '—',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: grade == null
                            ? AppTheme.deepNavy
                            : AppTheme.primaryTeal,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _isSaving ||
                      classId == null ||
                      selectedStudentId == null
                  ? null
                  : () => _saveResult(selectedStudentId),
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _isSaving ? 'Saving...' : 'Save Result',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _validateMarks(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter the student’s marks';
    }

    final score = double.tryParse(value);

    if (score == null || score < 0 || score > 100) {
      return 'Marks must be between 0 and 100';
    }

    return null;
  }

  Future<void> _saveResult(String studentId) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final classScope = TeacherClassScope.of(context);
      final classId = classScope.selectedClassId;

      if (classId == null) {
        throw StateError('No class is selected.');
      }

      final student = MockDataService.studentsForClass(
        classId,
      ).firstWhere(
        (item) => item.id == studentId,
      );

      final score = double.parse(_marksController.text);

      final result = SubjectResult(
        studentId: studentId,
        classId: student.classId,
        subject: _subject,
        score: score,
        maxScore: 100,
        grade: MockDataService.gradeForScore(score),
        term: _term,
        assessmentName: '$_term Assessment',
        timestamp: DateTime.now(),
      );

      await FirestoreService.instance.saveResult(result);

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${student.name} · $_subject saved with grade ${result.grade}',
          ),
        ),
      );

      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save result: $error'),
        ),
      );
    }
  }
}
