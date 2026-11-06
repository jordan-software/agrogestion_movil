// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registros_pendientes_dao.dart';

// ignore_for_file: type=lint
mixin _$RegistrosPendientesDaoMixin on DatabaseAccessor<AppDatabase> {
  $RegistrosPendientesTable get registrosPendientes =>
      attachedDatabase.registrosPendientes;
  RegistrosPendientesDaoManager get managers =>
      RegistrosPendientesDaoManager(this);
}

class RegistrosPendientesDaoManager {
  final _$RegistrosPendientesDaoMixin _db;
  RegistrosPendientesDaoManager(this._db);
  $$RegistrosPendientesTableTableManager get registrosPendientes =>
      $$RegistrosPendientesTableTableManager(
        _db.attachedDatabase,
        _db.registrosPendientes,
      );
}
