import 'user_role.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.title,
    this.phone,
    this.studentId,
    this.classId,
    this.facultyId,
    this.classIds = const [],
    String? approvalStatus,
  }) : approvalStatus = approvalStatus ?? 'approved';

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String title;
  final String? phone;
  final String? studentId;

  // Existing single-class field (kept for compatibility).
  final String? classId;

  // Teacher's Faculty ID.
  final String? facultyId;

  // All classes assigned to this teacher.
  final List<String> classIds;

  final String approvalStatus;

  bool get isTeacherApproved =>
      role != UserRole.teacher || approvalStatus == 'approved';

  // Supports old profiles that only have classId.
  List<String> get teacherClassIds {
    final normalizedClassId = classId?.trim().toUpperCase();
    if (normalizedClassId != null && normalizedClassId.isNotEmpty) {
      return [normalizedClassId];
    }

    for (final id in classIds) {
      final normalizedId = id.trim().toUpperCase();
      if (normalizedId.isNotEmpty) return [normalizedId];
    }
    return const [];
  }

  UserProfile copyWith({
    String? classId,
    String? facultyId,
    List<String>? classIds,
    String? approvalStatus,
  }) {
    return UserProfile(
      id: id,
      name: name,
      email: email,
      role: role,
      title: title,
      phone: phone,
      studentId: studentId,
      classId: classId ?? this.classId,
      facultyId: facultyId ?? this.facultyId,
      classIds: classIds ?? this.classIds,
      approvalStatus: approvalStatus ?? this.approvalStatus,
    );
  }
}
