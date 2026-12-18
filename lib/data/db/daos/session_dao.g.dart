// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_dao.dart';

// ignore_for_file: type=lint
mixin _$SessionDaoMixin on DatabaseAccessor<AppDatabase> {
  $WatchSessionsTable get watchSessions => attachedDatabase.watchSessions;
  SessionDaoManager get managers => SessionDaoManager(this);
}

class SessionDaoManager {
  final _$SessionDaoMixin _db;
  SessionDaoManager(this._db);
  $$WatchSessionsTableTableManager get watchSessions =>
      $$WatchSessionsTableTableManager(_db.attachedDatabase, _db.watchSessions);
}
