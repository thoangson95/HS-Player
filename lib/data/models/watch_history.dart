import 'package:hive/hive.dart';

part 'watch_history.g.dart';

@HiveType(typeId: 2)
class WatchHistory extends HiveObject {
  @HiveField(0)
  String channelId;

  @HiveField(1)
  String channelName;

  @HiveField(2)
  String groupTitle;

  @HiveField(3)
  String logo;

  @HiveField(4)
  DateTime watchedAt;

  @HiveField(5)
  int positionSeconds;

  @HiveField(6)
  int durationSeconds;

  @HiveField(7)
  bool isCompleted;

  @HiveField(8)
  String streamUrl;

  WatchHistory({
    required this.channelId,
    required this.channelName,
    required this.groupTitle,
    required this.logo,
    required this.watchedAt,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.isCompleted,
    this.streamUrl = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'channelId': channelId,
      'channelName': channelName,
      'groupTitle': groupTitle,
      'logo': logo,
      'watchedAt': watchedAt.millisecondsSinceEpoch,
      'positionSeconds': positionSeconds,
      'durationSeconds': durationSeconds,
      'isCompleted': isCompleted,
      'streamUrl': streamUrl,
    };
  }

  factory WatchHistory.fromMap(Map<String, dynamic> map) {
    return WatchHistory(
      channelId: map['channelId'] ?? '',
      channelName: map['channelName'] ?? '',
      groupTitle: map['groupTitle'] ?? '',
      logo: map['logo'] ?? '',
      watchedAt: DateTime.fromMillisecondsSinceEpoch(map['watchedAt'] ?? 0),
      positionSeconds: map['positionSeconds']?.toInt() ?? 0,
      durationSeconds: map['durationSeconds']?.toInt() ?? 0,
      isCompleted: map['isCompleted'] ?? false,
      streamUrl: map['streamUrl'] ?? '',
    );
  }
}
