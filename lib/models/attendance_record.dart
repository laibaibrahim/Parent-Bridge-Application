class AttendanceRecord {
  const AttendanceRecord({
    required this.studentId,
    required this.date,
    bool? isPresent,
    AttendanceStatus? status,
    this.classId,
    this.timestamp,
    this.markedBy,
    this.note,
  }) : status =
           status ??
           (isPresent == true
               ? AttendanceStatus.present
               : AttendanceStatus.absent),
       isPresent = status != null
           ? status != AttendanceStatus.absent
           : isPresent == true;

  final String studentId;
  final String? classId;
  final DateTime date;
  final bool isPresent;
  final AttendanceStatus status;
  final DateTime? timestamp;
  final String? markedBy;
  final String? note;
}

enum AttendanceStatus { present, absent, late }
