// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fotos_pendientes_dao.dart';

// ignore_for_file: type=lint
mixin _$FotosPendientesDaoMixin on DatabaseAccessor<AppDatabase> {
  $FotosPendientesTable get fotosPendientes => attachedDatabase.fotosPendientes;
  $TareasPorFinalizarTable get tareasPorFinalizar =>
      attachedDatabase.tareasPorFinalizar;
  FotosPendientesDaoManager get managers => FotosPendientesDaoManager(this);
}

class FotosPendientesDaoManager {
  final _$FotosPendientesDaoMixin _db;
  FotosPendientesDaoManager(this._db);
  $$FotosPendientesTableTableManager get fotosPendientes =>
      $$FotosPendientesTableTableManager(
        _db.attachedDatabase,
        _db.fotosPendientes,
      );
  $$TareasPorFinalizarTableTableManager get tareasPorFinalizar =>
      $$TareasPorFinalizarTableTableManager(
        _db.attachedDatabase,
        _db.tareasPorFinalizar,
      );
}
