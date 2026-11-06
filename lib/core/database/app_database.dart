import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../data/local/cache_dao.dart';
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
  tables: [RegistrosPendientes, CacheDatos],
  daos: [RegistrosPendientesDao, CacheDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _abrir());

  /// Una sola instancia en toda la app.
  static final AppDatabase instancia = AppDatabase();

  /// v1: Sprint 2 · v2: integración con el ERP (insumos, valores por columna)
  @override
  int get schemaVersion => 2;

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
        },
      );

  static QueryExecutor _abrir() => driftDatabase(name: 'agrogestion');
}
