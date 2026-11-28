class PerformanceWarning {
  const PerformanceWarning({
    required this.id,
    required this.studentId,
    required this.subject,
    required this.message,
    required this.createdAt,
    required this.severity,
  });

  final String id;
  final String studentId;
  final String subject;
  final String message;
  final DateTime createdAt;
  final String severity;
}
