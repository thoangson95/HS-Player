import 'package:hive/hive.dart';

part 'channel.g.dart';

@HiveType(typeId: 1)
class Channel extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String groupTitle;

  @HiveField(3)
  String logo;

  @HiveField(4)
  String groupLogo;

  @HiveField(5)
  String streamUrl;

  @HiveField(6)
  String playlistId;

  @HiveField(7)
  int sortOrder;
  
  double? progress; // Add progress for Continue Watching
  
  Channel({
    required this.id,
    required this.name,
    required this.groupTitle,
    required this.logo,
    required this.groupLogo,
    required this.streamUrl,
    required this.playlistId,
    required this.sortOrder,
    this.progress,
  });
}
