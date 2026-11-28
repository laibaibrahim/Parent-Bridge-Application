class SubjectResult {
  const SubjectResult({
    required this.studentId,
    required this.subject,
    required this.score,
    required this.maxScore,
    required this.grade,
    required this.term,
    this.classId,
    this.assessmentName,
    this.timestamp,
  });

  final String studentId;
  final String subject;
  final double score;
  final double maxScore;
  final String grade;
  final String term;
  final String? classId;
  final String? assessmentName;
  final DateTime? timestamp;

  double get marks => score;
  double get totalMarks => maxScore;
  String get effectiveAssessmentName => assessmentName ?? term;

  double get percentage => maxScore == 0 ? 0 : score / maxScore * 100;
}
