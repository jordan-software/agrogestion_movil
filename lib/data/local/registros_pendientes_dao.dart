import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../models/registro_request.dart';

part 'registros_pendientes_dao.g.dart';

@DriftAccessor(tables: [RegistrosPendientes])
class RegistrosPendientesDao extends DatabaseAccessor<AppDatabase>
    with _$RegistrosPendientesDaoMixin {
  RegistrosPendientesDao(super.db);

  /// Guarda un registro hecho sin conexión (mismo uuid = no se duplica).
  Future<void> insertar(RegistroRequest r) {
    return into(registrosPendientes).insert(
      RegistrosPendientesCompanion.insert(
        uuid: r.uuid,
        tareaId: r.tareaId,
        plantaId: Value(r.plantaId),
        fechaRealizacion: r.fechaRealizacion,
        valores: jsonEncode(r.valores),
        insumos: Value(
          r.insumos.isEmpty ? null : jsonEncode(r.insumos.map((i) => i.toJson()).toList()),
        ),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  /// El estudiante corrigió un registro que aún no se envía: se cambian sus datos
  /// (mismo uuid) y vuelve a la cola, aunque el servidor lo hubiera rechazado.
  Future<void> actualizarValores(String uuid, Map<String, Object> valores) {
    return (update(registrosPendientes)..where((t) => t.uuid.equals(uuid))).write(
      RegistrosPendientesCompanion(
        valores: Value(jsonEncode(valores)),
        estado: const Value('PENDIENTE'),
        intentos: const Value(0),
        ultimoError: const Value(null),
      ),
    );
  }

  /// Registros locales, del más antiguo al más nuevo (así se suben en orden).
  Future<List<RegistroPendienteFila>> listar({String? estado}) {
    final consulta = select(registrosPendientes)
      ..orderBy([(t) => OrderingTerm.asc(t.creadoEn)]);
    if (estado != null) consulta.where((t) => t.estado.equals(estado));
    return consulta.get();
  }

  /// Igual que listar, pero la UI se actualiza sola cuando cambia la tabla.
  Stream<List<RegistroPendienteFila>> vigilar() {
    return (select(registrosPendientes)
          ..orderBy([(t) => OrderingTerm.asc(t.creadoEn)]))
        .watch();
  }

  /// Cantidad de registros en un estado, en tiempo real.
  Stream<int> vigilarConteo({String estado = 'PENDIENTE'}) {
    final total = registrosPendientes.uuid.count();
    return (selectOnly(registrosPendientes)
          ..addColumns([total])
          ..where(registrosPendientes.estado.equals(estado)))
        .map((fila) => fila.read(total) ?? 0)
        .watchSingle();
  }

  /// ¿Ya existe un registro local de esa tarea/planta? (null = todo el lote)
  Future<bool> existe(int tareaId, int? plantaId) async {
    final consulta = select(registrosPendientes)
      ..where((t) => t.tareaId.equals(tareaId))
      ..where((t) => plantaId == null ? t.plantaId.isNull() : t.plantaId.equals(plantaId))
      ..limit(1);
    return (await consulta.getSingleOrNull()) != null;
  }

  /// El servidor confirmó el registro.
  Future<void> eliminar(String uuid) {
    return (delete(registrosPendientes)..where((t) => t.uuid.equals(uuid))).go();
  }

  /// Falla temporal (sin red, servidor caído): se reintenta después.
  Future<void> sumarIntento(String uuid, String mensaje) {
    return customUpdate(
      'UPDATE registros_pendientes SET intentos = intentos + 1, ultimo_error = ? WHERE uuid = ?',
      variables: [Variable.withString(mensaje), Variable.withString(uuid)],
      updates: {registrosPendientes},
    );
  }

  /// El servidor rechazó el registro: no se reintenta solo.
  Future<void> marcarError(String uuid, String mensaje) {
    return (update(registrosPendientes)..where((t) => t.uuid.equals(uuid))).write(
      RegistrosPendientesCompanion(
        estado: const Value('ERROR'),
        ultimoError: Value(mensaje),
      ),
    );
  }

  /// Vuelve a poner en cola los que quedaron con error.
  Future<void> reintentarErrores() {
    return (update(registrosPendientes)..where((t) => t.estado.equals('ERROR'))).write(
      const RegistrosPendientesCompanion(estado: Value('PENDIENTE')),
    );
  }
}

/// Ayudantes sobre una fila de la tabla.
extension RegistroPendienteX on RegistroPendienteFila {
  bool get conError => estado == 'ERROR';

  Map<String, Object> get valoresMapa {
    final mapa = jsonDecode(valores) as Map<String, dynamic>;
    return mapa.map((k, v) => MapEntry(k, v as Object));
  }

  List<InsumoUsado> get insumosUsados {
    final texto = insumos;
    if (texto == null || texto.isEmpty) return const [];
    return (jsonDecode(texto) as List<dynamic>)
        .map((e) => InsumoUsado.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Rearma la petición tal cual se habría enviado con internet.
  RegistroRequest aRequest() => RegistroRequest(
        uuid: uuid,
        tareaId: tareaId,
        plantaId: plantaId,
        fechaRealizacion: fechaRealizacion,
        valores: valoresMapa,
        insumos: insumosUsados,
      );
}
