import 'package:hive/hive.dart';

@HiveType(typeId: 2)
class User {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String name;
  @HiveField(2)
  final String username;
  @HiveField(3)
  final String? profilePicture;

  const User({
    required this.id,
    required this.name,
    required this.username,
    this.profilePicture,
  });

  factory User.fromRow(Map<String, Object?> row) => User(
    id: row['id'] as String,
    name: row['name'] as String,
    username: row['username'] as String,
    profilePicture: row['profile_picture'] as String?,
  );

  User copyWith({
    String? id,
    String? name,
    String? username,
    String? profilePicture,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      profilePicture: profilePicture ?? this.profilePicture,
    );
  }
}
