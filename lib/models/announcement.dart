class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.publishedAt,
    required this.audience,
    this.category = 'Events',
    this.author,
    this.isPublished = true,
    this.classId,
    this.teacherId,
  });

  final String id;
  final String title;
  final String body;
  final DateTime publishedAt;
  final String audience;
  final String category;
  final String? author;
  final bool isPublished;
  final String? classId;
  final String? teacherId;

  String get description => body;
}
