import 'dart:io';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

part 'fotos_pendientes_dao.g.dart';

/// Cola local de fotos de evidencia (sobrevive a cerrar la app y a quedarse sin señal)
/// y lista de tareas que hay que intentar finalizar después de subir sus fotos.
@DriftAccessor(tables: [FotosPendientes, TareasPorFinalizar])
class FotosPendientesDao extends DatabaseAccessor<AppDatabase> with _$FotosPendientesDaoMixin {
  FotosPendientesDao(super.db);

  /// Espera antes de cada reintento: 30 s, 2 min y luego 10 min.
  static const _esperas = [Duration(seconds: 30), Duration(minutes: 2), Duration(minutes: 10)];

  // ------------------------------------------------------------ fotos

  Future<void> insertar({
    required String uuid,
    required int tareaId,
    String? registroUuid,
    required String ruta,
    required DateTime tomadaEn,
    bool borrador = false,
  }) {
    return into(fotosPendientes).insert(
      FotosPendientesCompanion.insert(
        uuid: uuid,
        tareaId: tareaId,
        registroUuid: Value(registroUuid),
        ruta: ruta,
        tomadaEn: tomadaEn,
        estado: Value(borrador ? 'BORRADOR' : 'PENDIENTE'),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  /// Fotos listas para subir ahora (PENDIENTE y ya pasó su espera), de la más antigua a la más nueva.
  /// [conRegistro]: false = solo fotos de la tarea · true = solo fotos de una planta.
  Future<List<FotoPendienteFila>> listasParaSubir({required bool conRegistro}) {
    final ahora = DateTime.now();
    return (select(fotosPendientes)
          ..where((t) => t.estado.equals('PENDIENTE'))
          ..where((t) => t.proximoIntento.isNull() | t.proximoIntento.isSmallerOrEqualValue(ahora))
          ..where((t) => conRegistro ? t.registroUuid.isNotNull() : t.registroUuid.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.creadoEn)]))
        .get();
  }

  /// Todas las fotos en el celular (para contar las de cada tarea).
  Future<List<FotoPendienteFila>> listar() {
    return (select(fotosPendientes)..orderBy([(t) => OrderingTerm.asc(t.creadoEn)])).get();
  }

  /// Fotos de una tarea en tiempo real (vista previa en la tarjeta).
  Stream<List<FotoPendienteFila>> vigilarDeTarea(int tareaId) {
    return (select(fotosPendientes)
          ..where((t) => t.tareaId.equals(tareaId))
          ..orderBy([(t) => OrderingTerm.asc(t.creadoEn)]))
        .watch();
  }

  /// Todas las fotos en el celular, en tiempo real (aviso de sincronización).
  Stream<List<FotoPendienteFila>> vigilar() {
    return (select(fotosPendientes)..orderBy([(t) => OrderingTerm.asc(t.creadoEn)])).watch();
  }

  /// ¿La tarea todavía tiene fotos en cola? (no se intenta finalizar hasta que suban)
  Future<bool> hayPendientesDeTarea(int tareaId) async {
    final fila = await (select(fotosPendientes)
          ..where((t) => t.tareaId.equals(tareaId))
          ..where((t) => t.estado.equals('PENDIENTE'))
          ..limit(1))
        .getSingleOrNull();
    return fila != null;
  }

  /// El ERP confirmó la foto (200/201) o el estudiante la quitó antes de subirla:
  /// se borra la fila y el archivo del celular.
  /// [conservarCopia]: la foto ya llegó al ERP; el archivo se mueve a «subidas/<uuid>.jpg»
  /// para seguir viéndola sin internet (formulario e historial).
  Future<void> eliminar(String uuid, {bool conservarCopia = false}) async {
    final fila = await (select(fotosPendientes)..where((t) => t.uuid.equals(uuid))).getSingleOrNull();
    if (fila == null) return;
    await (delete(fotosPendientes)..where((t) => t.uuid.equals(uuid))).go();
    try {
      final archivo = File(fila.ruta);
      if (!await archivo.exists()) return;
      if (conservarCopia) {
        final subidas = Directory('${archivo.parent.path}/subidas');
        if (!await subidas.exists()) await subidas.create(recursive: true);
        await archivo.rename('${subidas.path}/$uuid.jpg');
      } else {
        await archivo.delete();
      }
    } catch (_) {
      // Si el archivo ya no estaba, no pasa nada.
    }
  }

  /// Falla pasajera (sin señal, 404 porque el registro aún no llegó, 429, 5xx):
  /// se reintenta después de una espera que va creciendo.
  Future<void> posponer(FotoPendienteFila foto, String mensaje) {
    final espera = _esperas[foto.intentos.clamp(0, _esperas.length - 1)];
    return (update(fotosPendientes)..where((t) => t.uuid.equals(foto.uuid))).write(
      FotosPendientesCompanion(
        intentos: Value(foto.intentos + 1),
        ultimoError: Value(mensaje),
        proximoIntento: Value(DateTime.now().add(espera)),
      ),
    );
  }

  /// El ERP la rechazó (400, 403, 409, 413, 415, 422): no se reintenta sola.
  Future<void> marcarError(String uuid, String mensaje) {
    return (update(fotosPendientes)..where((t) => t.uuid.equals(uuid))).write(
      FotosPendientesCompanion(estado: const Value('ERROR'), ultimoError: Value(mensaje)),
    );
  }

  /// Su registro fue rechazado (p. ej. la planta ya la registró un compañero): no se reintentan solas.
  Future<void> marcarErrorDeRegistro(String registroUuid, String mensaje) {
    return (update(fotosPendientes)
          ..where((t) => t.registroUuid.equals(registroUuid))
          ..where((t) => t.estado.equals('PENDIENTE')))
        .write(FotosPendientesCompanion(estado: const Value('ERROR'), ultimoError: Value(mensaje)));
  }

  /// Se descartó el registro: sus fotos también se borran del celular.
  Future<void> eliminarDeRegistro(String registroUuid) async {
    final fotos =
        await (select(fotosPendientes)..where((t) => t.registroUuid.equals(registroUuid))).get();
    for (final f in fotos) {
      await eliminar(f.uuid);
    }
  }

  /// «Reintentar»: las rechazadas vuelven a la cola sin espera (los borradores no se tocan).
  Future<void> reintentarTodas() {
    return (update(fotosPendientes)..where((t) => t.estado.isIn(['ERROR', 'PENDIENTE']))).write(
      const FotosPendientesCompanion(
        estado: Value('PENDIENTE'),
        proximoIntento: Value(null),
      ),
    );
  }

  // ------------------------------------------------------------ borradores del formulario

  /// Se guardó el registro: las fotos tomadas en el formulario pasan a la cola de subida.
  Future<void> confirmarBorradores(Iterable<String> uuids) {
    if (uuids.isEmpty) return Future.value();
    return (update(fotosPendientes)
          ..where((t) => t.uuid.isIn(uuids.toList()))
          ..where((t) => t.estado.equals('BORRADOR')))
        .write(const FotosPendientesCompanion(estado: Value('PENDIENTE')));
  }

  /// Borradores que quedaron si la app se cerró con el formulario abierto: se borran.
  Future<void> descartarBorradores() async {
    final borradores =
        await (select(fotosPendientes)..where((t) => t.estado.equals('BORRADOR'))).get();
    for (final f in borradores) {
      await eliminar(f.uuid);
    }
  }

  /// Solo quita las esperas (al recuperar la conexión); los rechazos siguen marcados.
  Future<void> quitarEsperas() {
    return (update(fotosPendientes)..where((t) => t.estado.equals('PENDIENTE')))
        .write(const FotosPendientesCompanion(proximoIntento: Value(null)));
  }

  // ------------------------------------------------------------ tareas por finalizar

  /// Se subió una foto de la tarea: hay que intentar finalizarla.
  Future<void> marcarPorFinalizar(int tareaId, DateTime fecha) {
    return into(tareasPorFinalizar).insertOnConflictUpdate(
      TareaPorFinalizarFila(tareaId: tareaId, fecha: fecha),
    );
  }

  Future<List<TareaPorFinalizarFila>> porFinalizar() => select(tareasPorFinalizar).get();

  Future<void> quitarPorFinalizar(int tareaId) {
    return (delete(tareasPorFinalizar)..where((t) => t.tareaId.equals(tareaId))).go();
  }
}
