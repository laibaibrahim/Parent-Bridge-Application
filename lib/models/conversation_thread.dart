import 'user_role.dart';

class ConversationThread {
  const ConversationThread({
    required this.id,
    required this.participantId,
    required this.participantName,
    required this.participantRole,
    required this.roleLabel,
    required this.studentContext,
    this.ownerId,
    this.classId,
  });

  final String id;
  final String participantId;
  final String participantName;
  final UserRole participantRole;
  final String roleLabel;
  final String studentContext;
  final String? ownerId;
  final String? classId;
}
