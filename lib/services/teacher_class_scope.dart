
import 'package:flutter/material.dart';

class TeacherClassScope extends InheritedWidget {
  const TeacherClassScope({
    required this.selectedClassId,
    required this.assignedClassIds,
    required this.onClassChanged,
    required super.child,
    super.key,
  });

  final String? selectedClassId;
  final List<String> assignedClassIds;
  final ValueChanged<String> onClassChanged;

  static TeacherClassScope of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<TeacherClassScope>();

    assert(scope != null, 'TeacherClassScope not found in widget tree.');
    return scope!;
  }

  @override
  bool updateShouldNotify(TeacherClassScope oldWidget) {
    return selectedClassId != oldWidget.selectedClassId ||
        assignedClassIds != oldWidget.assignedClassIds;
  }
}
