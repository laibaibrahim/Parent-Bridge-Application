import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'parent_widgets.dart';

class ChildProfileScreen extends StatelessWidget {
  const ChildProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final classId = AuthService.currentClassId ?? student?.classId ?? '';
    return ParentPageScaffold(
      title: 'Child Profile',
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 34,
                    backgroundColor: Color(0xFFE0F2EF),
                    child: Icon(
                      Icons.person_rounded,
                      size: 36,
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    student.name,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    student.className,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  _StudentInfoRow(label: 'Student ID', value: student.id),
                  _StudentInfoRow(label: 'Roll No.', value: student.rollNumber),
                  _ClassTeacherInfoRow(classId: classId),
                  const _StudentInfoRow(
                    label: 'Academic Year',
                    value: '2026–2027',
                  ),
                  const _StudentInfoRow(
                    label: 'Status',
                    value: 'Active',
                    valueColor: AppTheme.primaryTeal,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    'Digital Student ID',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Show this secure school ID when requested.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: QrImageView(
                      data: student.id,
                      version: QrVersions.auto,
                      size: 190,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                      semanticsLabel: 'QR code for student ID ${student.id}',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    student.id,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(letterSpacing: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassTeacherInfoRow extends StatefulWidget {
  const _ClassTeacherInfoRow({required this.classId});

  final String classId;

  @override
  State<_ClassTeacherInfoRow> createState() => _ClassTeacherInfoRowState();
}

class _ClassTeacherInfoRowState extends State<_ClassTeacherInfoRow> {
  late final Stream<UserProfile?> _teacherStream;

  @override
  void initState() {
    super.initState();
    _teacherStream = FirestoreService.instance.watchClassTeacher(
      classId: widget.classId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: _teacherStream,
      builder: (context, snapshot) {
        final value = snapshot.hasError
            ? 'Could not load'
            : snapshot.connectionState == ConnectionState.waiting
            ? 'Loading...'
            : snapshot.data == null
            ? 'Not assigned yet'
            : snapshot.data!.name.trim().isEmpty
            ? 'Name unavailable'
            : snapshot.data!.name.trim();
        return _StudentInfoRow(label: 'Class Teacher', value: value);
      },
    );
  }
}

class _StudentInfoRow extends StatelessWidget {
  const _StudentInfoRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: valueColor ?? AppTheme.deepNavy,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
