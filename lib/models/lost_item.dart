import 'package:hive/hive.dart';

@HiveType(typeId: 0)
class LostItem {
  @HiveField(0)
  final String? id;
  @HiveField(1)
  final String title;
  @HiveField(2)
  final String category;
  @HiveField(3)
  final String location;
  @HiveField(4)
  final String description;
  @HiveField(5)
  final String status;
  @HiveField(6)
  final String itemStatus;
  @HiveField(7)
  final DateTime createdAt;
  @HiveField(8)
  final List<String> photoPaths;
  @HiveField(9)
  final String? userId;
  @HiveField(10)
  final String? phone;

  LostItem({
    this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.description,
    required this.status,
    String? itemStatus,
    required this.createdAt,
    this.photoPaths = const [],
    this.userId,
    this.phone,
  }) : itemStatus = itemStatus ?? (status == 'Hilang' ? 'Hilang' : 'Ketemu');

  String get date {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) {
      return now.difference(createdAt).inMinutes < 1 ? 'Baru saja' : 'Hari ini';
    }
    if (diff == 1) return 'Kemarin';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'title': title,
    'category': category,
    'location': location,
    'description': description,
    'status': status,
    'item_status': itemStatus,
    'created_at': createdAt.toIso8601String(),
    'user_id': userId,
    'phone': phone,
    'photos': photoPaths,
  };

  factory LostItem.fromRow(Map<String, Object?> row) => LostItem(
    id: row['id'] as String?,
    title: row['title'] as String,
    category: row['category'] as String,
    location: row['location'] as String,
    description: row['description'] as String,
    status: row['status'] as String,
    itemStatus: row['item_status'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    photoPaths: List<String>.from(row['photos'] as List? ?? []),
    userId: row['user_id'] as String?,
    phone: row['phone'] as String?,
  );
}
