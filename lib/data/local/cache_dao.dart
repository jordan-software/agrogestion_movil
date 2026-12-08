import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

part 'cache_dao.g.dart';

/// Lo que se leyó de la caché y cuándo se descargó.
class DatoCache {
  const DatoCache(this.datos, this.actualizadoEn);

  final dynamic datos;
  final DateTime actualizadoEn;
}

@DriftAccessor(tables: [CacheDatos])
class CacheDao extends DatabaseAccessor<AppDatabase> with _$CacheDaoMixin {
  CacheDao(super.db);

  static const claveTareas = 'tareas_asignadas';

  /// Tareas en grupo: compañeros y plantas que ya registraron (backend-produccion).
  static const claveGrupos = 'grupos_tareas';
  static String clavePlantas(int tareaId) => 'plantas_tarea_$tareaId';

  /// Guarda (o reemplaza) el JSON recibido del servidor.
  Future<void> guardar(String clave, Object datos) {
    return into(cacheDatos).insertOnConflictUpdate(
      CacheDatosCompanion.insert(
        clave: clave,
        datos: jsonEncode(datos),
        actualizadoEn: DateTime.now(),
      ),
    );
  }

  Future<DatoCache?> leer(String clave) async {
    final fila = await (select(cacheDatos)..where((t) => t.clave.equals(clave)))
        .getSingleOrNull();
    if (fila == null) return null;
    return DatoCache(jsonDecode(fila.datos), fila.actualizadoEn);
  }

  /// Al cerrar sesión: que el siguiente estudiante no vea las tareas del anterior.
  Future<void> limpiar() => delete(cacheDatos).go();

  /// Borra las copias del historial que no se actualizan hace más de [dias] días.
  /// (Cada semana consultada guarda su copia; sin esto se acumulan.)
  Future<int> limpiarHistorialesViejos({int dias = 30}) {
    final limite = DateTime.now().subtract(Duration(days: dias));
    return (delete(cacheDatos)
          ..where((t) =>
              t.clave.like('historial_%') & t.actualizadoEn.isSmallerThanValue(limite)))
        .go();
  }
}