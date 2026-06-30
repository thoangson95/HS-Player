// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'movie_skip_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class MovieSkipSettingsAdapter extends TypeAdapter<MovieSkipSettings> {
  @override
  final int typeId = 4;

  @override
  MovieSkipSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return MovieSkipSettings(
      movieId: fields[0] as String,
      movieName: fields[1] as String,
      skipIntroStartSeconds: fields[2] == null ? 0 : fields[2] as int,
      skipIntroDurationSeconds: fields[3] == null ? 0 : fields[3] as int,
      skipAdDurationSeconds: fields[4] == null ? 0 : fields[4] as int,
    );
  }

  @override
  void write(BinaryWriter writer, MovieSkipSettings obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.movieId)
      ..writeByte(1)
      ..write(obj.movieName)
      ..writeByte(2)
      ..write(obj.skipIntroStartSeconds)
      ..writeByte(3)
      ..write(obj.skipIntroDurationSeconds)
      ..writeByte(4)
      ..write(obj.skipAdDurationSeconds);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MovieSkipSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
