// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'watch_history.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class WatchHistoryAdapter extends TypeAdapter<WatchHistory> {
  @override
  final int typeId = 2;

  @override
  WatchHistory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return WatchHistory(
      channelId: fields[0] as String,
      channelName: fields[1] as String,
      groupTitle: fields[2] as String,
      logo: fields[3] as String,
      watchedAt: fields[4] as DateTime,
      positionSeconds: fields[5] as int,
      durationSeconds: fields[6] as int,
      isCompleted: fields[7] as bool,
      streamUrl: fields[8] as String,
    );
  }

  @override
  void write(BinaryWriter writer, WatchHistory obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.channelId)
      ..writeByte(1)
      ..write(obj.channelName)
      ..writeByte(2)
      ..write(obj.groupTitle)
      ..writeByte(3)
      ..write(obj.logo)
      ..writeByte(4)
      ..write(obj.watchedAt)
      ..writeByte(5)
      ..write(obj.positionSeconds)
      ..writeByte(6)
      ..write(obj.durationSeconds)
      ..writeByte(7)
      ..write(obj.isCompleted)
      ..writeByte(8)
      ..write(obj.streamUrl);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WatchHistoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
