import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../models/attendance_record.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'teacher_widgets.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({
    this.initialStudentId,
    this.enableCamera = true,
    super.key,
  });

  final String? initialStudentId;
  final bool enableCamera;

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  late final MobileScannerController _controller;
  String? _selectedStudentId;
  bool _isProcessing = false;
  String? _lastScanMessage;
  Timer? _processTimer;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      autoStart: widget.enableCamera,
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    final classStudents = MockDataService.studentsForClass(
      AuthService.teacherClassId,
    );
    final requestedId = widget.initialStudentId?.toUpperCase();
    _selectedStudentId = classStudents.any((item) => item.id == requestedId)
        ? requestedId
        : classStudents.isEmpty
        ? null
        : classStudents.first.id;
  }

  @override
  void dispose() {
    _processTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final classId = AuthService.teacherClassId;
    final classStudents = MockDataService.studentsForClass(classId);
    final counts = MockDataService.attendanceCountsForToday(classId: classId);
    final scanHasError =
        _lastScanMessage?.contains('already marked') == true ||
        _lastScanMessage?.contains('not found') == true;
    return TeacherPageScaffold(
      title: 'QR Attendance Scanner',
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const FirestoreStatusPanel(collection: 'attendance_records'),
          Text(
            'Scan a student ID to record today’s attendance.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (_lastScanMessage != null) ...[
            const SizedBox(height: 10),
            Card(
              margin: EdgeInsets.zero,
              color: scanHasError
                  ? const Color(0xFFFFF1F0)
                  : const Color(0xFFEAF6F4),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Icon(
                      scanHasError
                          ? Icons.info_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      color: scanHasError
                          ? const Color(0xFFD64545)
                          : AppTheme.primaryTeal,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_lastScanMessage!)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 300,
              child: widget.enableCamera
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _controller,
                          onDetect: _onDetect,
                          errorBuilder: (context, error, child) =>
                              _cameraError(error.toString()),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Row(
                            children: [
                              ValueListenableBuilder<MobileScannerState>(
                                valueListenable: _controller,
                                builder: (context, state, child) {
                                  return IconButton.filledTonal(
                                    tooltip: 'Toggle flashlight',
                                    onPressed: _controller.toggleTorch,
                                    icon: Icon(
                                      state.torchState == TorchState.on
                                          ? Icons.flash_on_rounded
                                          : Icons.flash_off_rounded,
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 6),
                              IconButton.filledTonal(
                                tooltip: 'Switch camera',
                                onPressed: _controller.switchCamera,
                                icon: const Icon(Icons.cameraswitch_rounded),
                              ),
                            ],
                          ),
                        ),
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 218,
                              height: 150,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : _cameraError('Camera preview disabled for this session.'),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ScannerStat(
                  label: 'Present today',
                  value: '${counts['present']}',
                  color: AppTheme.primaryTeal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ScannerStat(
                  label: 'Absent today',
                  value: '${counts['absent']}',
                  color: const Color(0xFFD64545),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (classId == null)
            const Text('No class is assigned to this teacher account.')
          else if (classStudents.isEmpty)
            Text('No students are assigned to Class $classId yet.')
          else
            DropdownButtonFormField<String>(
              initialValue: _selectedStudentId,
              decoration: const InputDecoration(
                labelText: 'Simulate scan for student',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              items: classStudents
                  .map(
                    (student) => DropdownMenuItem(
                      value: student.id,
                      child: Text('${student.name} · ${student.id}'),
                    ),
                  )
                  .toList(),
              onChanged: (id) => setState(() => _selectedStudentId = id),
            ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _selectedStudentId == null
                ? null
                : () => _processStudentId(_selectedStudentId!),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Simulate QR Scan'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.list_alt_rounded),
            label: const Text('View Attendance Records'),
          ),
        ],
      ),
    );
  }

  Widget _cameraError(String error) {
    return ColoredBox(
      color: const Color(0xFF172B4D),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 38,
              ),
              const SizedBox(height: 10),
              const Text(
                'Camera unavailable',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                error,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Use the simulate scan below to test attendance.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;
    for (final barcode in capture.barcodes) {
      final studentId = barcode.rawValue?.trim();
      if (studentId != null && studentId.isNotEmpty) {
        unawaited(_processStudentId(studentId));
        return;
      }
    }
  }

  Future<void> _processStudentId(String studentId) async {
    if (_isProcessing) return;
    _isProcessing = true;
    try {
      final result = await FirestoreService.instance.markPresentToday(
        studentId,
        classId: AuthService.teacherClassId,
      );
      String? studentName;
      for (final student in MockDataService.students) {
        if (student.id.toUpperCase() == studentId.trim().toUpperCase() &&
            student.classId == AuthService.teacherClassId) {
          studentName = student.name;
          break;
        }
      }
      final message = switch (result) {
        AttendanceMarkResult.marked =>
          'Attendance marked present for ${studentName ?? studentId}',
        AttendanceMarkResult.updated =>
          'Attendance marked present for ${studentName ?? studentId}',
        AttendanceMarkResult.alreadyPresent =>
          'Attendance already marked for today',
        AttendanceMarkResult.studentNotFound =>
          'Student ID not found: $studentId',
      };

      if (mounted) {
        setState(() => _lastScanMessage = message);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              action: result == AttendanceMarkResult.alreadyPresent
                  ? SnackBarAction(
                      label: 'Change',
                      onPressed: () => _chooseExistingStatus(studentId),
                    )
                  : null,
            ),
          );
      }
    } catch (error) {
      if (mounted) {
        final message = 'Could not record attendance: $error';
        setState(() => _lastScanMessage = message);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      _processTimer?.cancel();
      _processTimer = Timer(const Duration(milliseconds: 1200), () {
        _isProcessing = false;
      });
    }
  }

  Future<void> _chooseExistingStatus(String studentId) async {
    final selectedStatus = await showDialog<AttendanceStatus>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Update today’s attendance'),
        children: AttendanceStatus.values
            .map(
              (status) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, status),
                child: Text(
                  status.name[0].toUpperCase() + status.name.substring(1),
                ),
              ),
            )
            .toList(),
      ),
    );
    if (selectedStatus == null || !mounted) return;
    final student = MockDataService.studentsForClass(AuthService.teacherClassId)
        .where((item) => item.id.toUpperCase() == studentId.toUpperCase());
    if (student.isEmpty) return;
    final now = DateTime.now();
    try {
      await FirestoreService.instance.saveAttendanceRecord(
        AttendanceRecord(
          studentId: student.first.id,
          classId: student.first.classId,
          date: DateTime(now.year, now.month, now.day),
          status: selectedStatus,
          timestamp: now,
          markedBy: AuthService.currentProfile?.id,
          note: 'Updated from QR scanner',
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Attendance updated to ${selectedStatus.name}.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update attendance: $error')),
      );
    }
  }
}

class _ScannerStat extends StatelessWidget {
  const _ScannerStat({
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
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Row(
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
