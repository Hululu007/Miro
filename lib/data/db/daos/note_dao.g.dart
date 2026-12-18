// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'note_dao.dart';

// ignore_for_file: type=lint
mixin _$NoteDaoMixin on DatabaseAccessor<AppDatabase> {
  $TimestampNotesTable get timestampNotes => attachedDatabase.timestampNotes;
  NoteDaoManager get managers => NoteDaoManager(this);
}

class NoteDaoManager {
  final _$NoteDaoMixin _db;
  NoteDaoManager(this._db);
  $$TimestampNotesTableTableManager get timestampNotes =>
      $$TimestampNotesTableTableManager(
        _db.attachedDatabase,
        _db.timestampNotes,
      );
}
