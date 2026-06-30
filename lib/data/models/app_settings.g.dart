// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_settings.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class AppSettingsAdapter extends TypeAdapter<AppSettings> {
  @override
  final int typeId = 3;

  @override
  AppSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AppSettings(
      playerType: fields[0] as String?,
      autoRefreshInterval: fields[1] == null ? 0 : fields[1] as int,
      seekStepSeconds: fields[2] == null ? 10 : fields[2] as int,
      showClockInPlayer: fields[3] == null ? false : fields[3] as bool,
      videoFitMode: fields[4] == null ? 'contain' : fields[4] as String,
      lowPerformanceMode: fields[5] == null ? false : fields[5] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, AppSettings obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.playerType)
      ..writeByte(1)
      ..write(obj.autoRefreshInterval)
      ..writeByte(2)
      ..write(obj.seekStepSeconds)
      ..writeByte(3)
      ..write(obj.showClockInPlayer)
      ..writeByte(4)
      ..write(obj.videoFitMode)
      ..writeByte(5)
      ..write(obj.lowPerformanceMode);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
