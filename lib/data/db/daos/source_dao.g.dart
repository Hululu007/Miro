// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'source_dao.dart';

// ignore_for_file: type=lint
mixin _$SourceDaoMixin on DatabaseAccessor<AppDatabase> {
  $VideoSourcesTable get videoSources => attachedDatabase.videoSources;
  SourceDaoManager get managers => SourceDaoManager(this);
}

class SourceDaoManager {
  final _$SourceDaoMixin _db;
  SourceDaoManager(this._db);
  $$VideoSourcesTableTableManager get videoSources =>
      $$VideoSourcesTableTableManager(_db.attachedDatabase, _db.videoSources);
}
