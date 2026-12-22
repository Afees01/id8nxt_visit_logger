import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

enum SyncStatus { pending, syncing, synced, failed }

extension SyncStatusLabel on SyncStatus {
  String get label => name[0].toUpperCase() + name.substring(1);
}

class Visit {
  Visit({
    required this.id,
    required this.name,
    this.note = '',
    required this.visitedAt,
    this.syncStatus = SyncStatus.pending,
    this.retryCount = 0,
  });

  static const _uuid = Uuid();

  static String newId() => _uuid.v4();

  final String id;
  final String name;
  final String note;
  final DateTime visitedAt;
  final SyncStatus syncStatus;
  final int retryCount;

  Visit copyWith({SyncStatus? syncStatus, int? retryCount}) => Visit(
        id: id,
        name: name,
        note: note,
        visitedAt: visitedAt,
        syncStatus: syncStatus ?? this.syncStatus,
        retryCount: retryCount ?? this.retryCount,
      );
}

class VisitAdapter extends TypeAdapter<Visit> {
  @override
  final int typeId = 0;

  @override
  Visit read(BinaryReader reader) {
    final fields = <int, dynamic>{};
    for (var i = reader.readByte(); i > 0; i--) {
      fields[reader.readByte()] = reader.read();
    }
    return Visit(
      id: fields[0] as String,
      name: fields[1] as String,
      note: fields[2] as String,
      visitedAt: DateTime.fromMillisecondsSinceEpoch(fields[3] as int),
      syncStatus: SyncStatus.values[fields[4] as int],
      retryCount: fields[5] as int,
    );
  }

  @override
  void write(BinaryWriter writer, Visit obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.note)
      ..writeByte(3)
      ..write(obj.visitedAt.millisecondsSinceEpoch)
      ..writeByte(4)
      ..write(obj.syncStatus.index)
      ..writeByte(5)
      ..write(obj.retryCount);
  }
}
