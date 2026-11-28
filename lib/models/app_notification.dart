class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.category,
    this.isRead = false,
    this.isImportant = false,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final String category;
  final bool isRead;
  final bool isImportant;
}
