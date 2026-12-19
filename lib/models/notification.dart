import 'package:hive/hive.dart';

@HiveType(typeId: 1)
class AppNotification {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String reportId;
  @HiveField(2)
  final String title;
  @HiveField(3)
  final String body;
  @HiveField(4)
  final bool isRead;
  @HiveField(5)
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.reportId,
    required this.title,
    required this.body,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromRow(Map<String, Object?> row) => AppNotification(
    id: row['id'] as String,
    reportId: row['report_id'] as String,
    title: row['title'] as String,
    body: row['body'] as String,
    isRead: row['is_read'] as bool,
    createdAt: DateTime.parse(row['created_at'] as String),
  );

  String get timeLabel {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) {
      final minutes = now.difference(createdAt).inMinutes;
      if (minutes < 1) return 'Baru saja';
      if (minutes < 60) return '$minutes menit lalu';
      return '${createdAt.hour.toString().padLeft(2, '0')}.${createdAt.minute.toString().padLeft(2, '0')}';
    }
    if (diff == 1) return 'Kemarin';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }
}
