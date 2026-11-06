// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cache_dao.dart';

// ignore_for_file: type=lint
mixin _$CacheDaoMixin on DatabaseAccessor<AppDatabase> {
  $CacheDatosTable get cacheDatos => attachedDatabase.cacheDatos;
  CacheDaoManager get managers => CacheDaoManager(this);
}

class CacheDaoManager {
  final _$CacheDaoMixin _db;
  CacheDaoManager(this._db);
  $$CacheDatosTableTableManager get cacheDatos =>
      $$CacheDatosTableTableManager(_db.attachedDatabase, _db.cacheDatos);
}
