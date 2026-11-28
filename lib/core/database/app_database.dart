import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../data/local/cache_dao.dart';
import '../../data/local/fotos_pendientes_dao.dart';
import '../../data/local/registros_pendientes_dao.dart';

part 'app_database.g.dart';

/// Registros hechos por el estudiante que todavía no llegan a la nube.
/// Cuando el servidor los confirma, se borran de aquí.
@DataClassName('RegistroPendienteFila')
class RegistrosPendientes extends Table {
  TextColumn get uuid => text()();
  IntColumn get tareaId => integer()();
  IntColumn get plantaId => integer().nullable()();
  DateTimeColumn get fechaRealizacion => dateTime()();

  /// Valores por columna en JSON: {"entero_1": 12, "texto_1": "FLOR_ABIERTA"}
  TextColumn get valores => text()();

  /// Insumos usados (acumulado de la tarea) en JSON: [{"insumo_id":1,"cantidad_usada":4.5}]
  TextColumn get insumos => text().nullable()();

  /// PENDIENTE = esperando conexión · ERROR = el servidor lo rechazó
  TextColumn get estado => text().withDefault(const Constant('PENDIENTE'))();
  IntColumn get intentos => integer().withDefault(const Constant(0))();
  TextColumn get ultimoError => text().nullable()();
  DateTimeColumn get creadoEn => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {uuid};
}

/// Fotos de evidencia (v13) tomadas por el estudiante que todavía no llegan al ERP.
/// El JPEG comprimido vive en la carpeta de la app; aquí solo su ficha.
/// Se borran (fila y archivo) solo cuando el ERP responde 200/201.
@DataClassName('FotoPendienteFila')
class FotosPendientes extends Table {
  /// uuid de la foto: se genera al tomarla y se reenvía igual en cada intento.
  TextColumn get uuid => text()();

  /// Tarea de la foto (la evidencia es de la tarea, no de cada planta).
  IntColumn get tareaId => integer()();

  /// Opcional: registros.uuid de la planta que muestra la foto.
  TextColumn get registroUuid => text().nullable()();

  /// Ruta del JPEG comprimido dentro de la carpeta de la app.
  TextColumn get ruta => text()();
  DateTimeColumn get tomadaEn => dateTime()();

  /// BORRADOR = tomada en el formulario, aún sin guardar el registro (no se sube)
  /// PENDIENTE = en cola · ERROR = el ERP la rechazó (no se reintenta sola)
  TextColumn get estado => text().withDefault(const Constant('PENDIENTE'))();
  IntColumn get intentos => integer().withDefault(const Constant(0))();
  TextColumn get ultimoError => text().nullable()();

  /// No se reintenta antes de esta hora (espera creciente: 30 s, 2 min, 10 min).
  DateTimeColumn get proximoIntento => dateTime().nullable()();
  DateTimeColumn get creadoEn => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {uuid};
}

/// Tareas a las que se les subió una foto y hay que intentar finalizar
/// (POST /movil/tareas/:id/finalizar). Persiste por si se corta la señal.
@DataClassName('TareaPorFinalizarFila')
class TareasPorFinalizar extends Table {
  IntColumn get tareaId => integer()();

  /// Hora real en que el estudiante terminó (la de la última foto o registro).
  DateTimeColumn get fecha => dateTime()();

  @override
  Set<Column> get primaryKey => {tareaId};
}

/// Última copia de datos descargados (tareas, historial) para usarlos sin internet.
@DataClassName('CacheFila')
class CacheDatos extends Table {
  TextColumn get clave => text()();
  TextColumn get datos => text()(); // JSON tal cual vino del servidor
  DateTimeColumn get actualizadoEn => dateTime()();

  @override
  Set<Column> get primaryKey => {clave};
}

@DriftDatabase(
  tables: [RegistrosPendientes, CacheDatos, FotosPendientes, TareasPorFinalizar],
  daos: [RegistrosPendientesDao, CacheDao, FotosPendientesDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _abrir());

  /// Una sola instancia en toda la app.
  static final AppDatabase instancia = AppDatabase();

  /// v1: Sprint 2 · v2: integración con el ERP (insumos, valores por columna)
  /// v3: fotos de evidencia (v13 del ERP)
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(registrosPendientes, registrosPendientes.insumos);
            // Datos con el formato anterior: se descartan (eran de prueba)
            await delete(registrosPendientes).go();
            await delete(cacheDatos).go();
          }
          if (from < 3) {
            // Solo tablas nuevas: no se pierden los registros guardados en el celular
            await m.createTable(fotosPendientes);
            await m.createTable(tareasPorFinalizar);
          }
        },
      );

  static QueryExecutor _abrir() => driftDatabase(name: 'agrogestion');
}
