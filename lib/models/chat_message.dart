class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.body,
    required this.sentAt,
    this.conversationId,
    this.isRead = false,
    this.isDeleted = false,
  });

  final String id;
  final String? conversationId;
  final String senderId;
  final String recipientId;
  final String body;
  final DateTime sentAt;
  final bool isRead;
  final bool isDeleted;

  String get receiverId => recipientId;
  String get message => body;
  DateTime get timestamp => sentAt;

  ChatMessage copyWith({bool? isRead, bool? isDeleted}) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      recipientId: recipientId,
      body: isDeleted == true ? '' : body,
      sentAt: sentAt,
      isRead: isRead ?? this.isRead,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }
}
