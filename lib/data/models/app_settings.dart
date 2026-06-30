import 'package:hive/hive.dart';

part 'app_settings.g.dart';

@HiveType(typeId: 3)
class AppSettings extends HiveObject {
  @HiveField(0)
  String? playerType; // Deprecated

  @HiveField(1, defaultValue: 0)
  int autoRefreshInterval; // 0 = always, 2, 4, 6, 24 hours

  @HiveField(2, defaultValue: 10)
  int seekStepSeconds;

  @HiveField(3, defaultValue: false)
  bool showClockInPlayer;

  @HiveField(4, defaultValue: 'contain')
  String videoFitMode;

  @HiveField(5, defaultValue: false)
  bool lowPerformanceMode;

  AppSettings({
    this.playerType,
    this.autoRefreshInterval = 0,
    this.seekStepSeconds = 10,
    this.showClockInPlayer = false,
    this.videoFitMode = 'contain',
    this.lowPerformanceMode = false,
  });
}
