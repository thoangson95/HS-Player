import 'package:hive/hive.dart';

part 'playlist.g.dart';

@HiveType(typeId: 0)
class Playlist extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String url;

  @HiveField(3)
  DateTime addedAt;

  @HiveField(4)
  DateTime updatedAt;

  @HiveField(5, defaultValue: false)
  bool isActive;

  Playlist({
    required this.id,
    required this.name,
    required this.url,
    required this.addedAt,
    required this.updatedAt,
    this.isActive = false,
  });
}
