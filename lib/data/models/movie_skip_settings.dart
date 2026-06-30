import 'package:hive/hive.dart';

part 'movie_skip_settings.g.dart';

@HiveType(typeId: 4)
class MovieSkipSettings extends HiveObject {
  @HiveField(0)
  String movieId;

  @HiveField(1)
  String movieName;

  @HiveField(2, defaultValue: 0)
  int skipIntroStartSeconds;

  @HiveField(3, defaultValue: 0)
  int skipIntroDurationSeconds;

  @HiveField(4, defaultValue: 0)
  int skipAdDurationSeconds;

  MovieSkipSettings({
    required this.movieId,
    required this.movieName,
    this.skipIntroStartSeconds = 0,
    this.skipIntroDurationSeconds = 0,
    this.skipAdDurationSeconds = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'movieId': movieId,
      'movieName': movieName,
      'skipIntroStartSeconds': skipIntroStartSeconds,
      'skipIntroDurationSeconds': skipIntroDurationSeconds,
      'skipAdDurationSeconds': skipAdDurationSeconds,
    };
  }

  factory MovieSkipSettings.fromMap(Map<String, dynamic> map) {
    return MovieSkipSettings(
      movieId: map['movieId']?.toString() ?? '',
      movieName: map['movieName']?.toString() ?? '',
      skipIntroStartSeconds: map['skipIntroStartSeconds']?.toInt() ?? 0,
      skipIntroDurationSeconds: map['skipIntroDurationSeconds']?.toInt() ?? 0,
      skipAdDurationSeconds: map['skipAdDurationSeconds']?.toInt() ?? 0,
    );
  }
}
