import 'dart:async';

import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/cache_dao.dart';
import '../local/registros_pendientes_dao.dart';
import '../models/tarea.dart';
import 'lotes_service.dart';

/// Tareas asignadas: se leen del ERP agronómico (GET /agronomia/mis-tareas).
class TareasService {
  TareasService({ApiClient? erp, AppDatabase? db})
      : _erp = erp ?? ApiClient(baseUrl: ApiConfig.erpUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _erp;
  final AppDatabase _db;

  CacheDao get _cache => _db.cacheDao;
  RegistrosPendientesDao get _pendientes => _db.registrosPendientesDao;

  /// Si la última lista vino de la copia local: cuándo se descargó (null = datos frescos).
  DateTime? datosDesde;

  /// Solo las tareas de Producción (las de Sanidad van en la app de Abad).
  Future<List<Tarea>> listarAsignadas() async {
    final (datos, desde) = await _obtener(ApiConfig.misTareas, CacheDao.claveTareas);
    datosDesde = desde;

    final tareas = datos
        .map((e) => Tarea.fromJson(e as Map<String, dynamic>))
        .where((t) => t.appRegistro == 'PRODUCCION' && t.estado != 'CANCELADA')
        .toList();

    // Con señal: se guardan los mapas de los lotes para verlos también sin conexión
    if (desde == null) {
      unawaited(LotesService().precargar(
        tareas.where((t) => t.requiereSeleccionPlanta && !t.realizada).map((t) => t.loteId),
      ));
    }

    return _sumarPendientes(tareas);
  }

  // ------------------------------------------------------------ internos

  /// Intenta el ERP; si no hay conexión (o no responde), usa la caché.
  Future<(List<dynamic>, DateTime?)> _obtener(String ruta, String clave) async {
    if (await Conectividad.hayRed()) {
      try {
        final datos = await _erp.get(ruta) as List<dynamic>;
        await _cache.guardar(clave, datos);
        return (datos, null);
      } on ApiException catch (e) {
        if (!e.esTemporal) rethrow; // 401, 403...: no se oculta con la caché
      }
    }

    final cache = await _cache.leer(clave);
    if (cache == null) {
      throw const ApiException(
        'Sin conexión y aún no hay tareas guardadas en el celular. '
        'Conéctate a internet al menos una vez.',
        sinConexion: true,
      );
    }
    return (cache.datos as List<dynamic>, cache.actualizadoEn);
  }

  /// Aplica a cada tarea los registros y las fotos que siguen en el celular sin subir.
  Future<List<Tarea>> _sumarPendientes(List<Tarea> tareas) async {
    final pendientes = await _pendientes.listar(estado: 'PENDIENTE');
    final fotos = (await _db.fotosPendientesDao.listar()).where((f) => f.estado == 'PENDIENTE');
    if (pendientes.isEmpty && fotos.isEmpty) return tareas;

    return tareas.map((t) {
      var tarea = t.conFotosLocales(fotos.where((f) => f.tareaId == t.id).length);
      for (final p in pendientes.where((p) => p.tareaId == t.id)) {
        tarea = tarea.conRegistro(
          finalizada: false,
          fueraDePlazo: _despuesDe(p.fechaRealizacion, t.fechaFin),
          local: true,
          plantaId: p.plantaId,
          registroUuid: p.uuid,
          insumosUsados: p.insumosUsados,
        );
      }
      return tarea;
    }).toList();
  }

  static bool _despuesDe(DateTime fecha, DateTime limite) =>
      DateTime(fecha.year, fecha.month, fecha.day)
          .isAfter(DateTime(limite.year, limite.month, limite.day));
}