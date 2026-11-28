class Student {
  const Student({
    required this.id,
    required this.name,
    required this.grade,
    required this.section,
    required this.rollNumber,
    required this.parentId,
    required this.attendancePercentage,
    required this.averageScore,
    required this.gradeLabel,
  });

  final String id;
  final String name;
  final int grade;
  final String section;
  final String rollNumber;
  final String parentId;
  final double attendancePercentage;
  final double averageScore;
  final String gradeLabel;

  Student copyWith({
    double? attendancePercentage,
    double? averageScore,
    String? gradeLabel,
  }) {
    return Student(
      id: id,
      name: name,
      grade: grade,
      section: section,
      rollNumber: rollNumber,
      parentId: parentId,
      attendancePercentage: attendancePercentage ?? this.attendancePercentage,
      averageScore: averageScore ?? this.averageScore,
      gradeLabel: gradeLabel ?? this.gradeLabel,
    );
  }

  String get classId => '$grade-${section.toUpperCase()}';

  String get className => 'Grade $grade - Section $section';
}
