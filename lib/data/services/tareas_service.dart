import 'dart:async';

import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/cache_dao.dart';
import '../local/registros_pendientes_dao.dart';
import '../models/tarea.dart';
import 'lotes_service.dart';
import 'sincronizacion_service.dart';

/// Tareas asignadas: se leen del ERP agronómico (GET /agronomia/mis-tareas).
/// Las tareas en grupo se completan con lo que registraron los compañeros
/// (GET /movil/tareas/grupo de backend-produccion).
class TareasService {
  TareasService({ApiClient? erp, ApiClient? produccion, AppDatabase? db})
      : _erp = erp ?? ApiClient(baseUrl: ApiConfig.erpUrl),
        _produccion = produccion ?? ApiClient(baseUrl: ApiConfig.produccionUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _erp;
  final ApiClient _produccion;
  final AppDatabase _db;

  CacheDao get _cache => _db.cacheDao;
  RegistrosPendientesDao get _pendientes => _db.registrosPendientesDao;

  /// Si la última lista vino de la copia local: cuándo se descargó (null = datos frescos).
  DateTime? datosDesde;

  /// Solo las tareas de Producción (las de Sanidad van en la app de Abad).
  Future<List<Tarea>> listarAsignadas() async {
    final (datos, desde) = await _obtener(ApiConfig.misTareas, CacheDao.claveTareas);
    datosDesde = desde;

    var tareas = datos
        .map((e) => Tarea.fromJson(e as Map<String, dynamic>))
        .where((t) => t.appRegistro == 'PRODUCCION' && t.estado != 'CANCELADA')
        .toList();
    tareas = await _conGrupos(tareas, enLinea: desde == null);

    // Con señal: se guardan los mapas de los lotes para verlos también sin conexión
    if (desde == null) {
      unawaited(LotesService().precargar(
        tareas.where((t) => t.requiereSeleccionPlanta && !t.realizada).map((t) => t.loteId),
      ));
    }

    final conPendientes = await _sumarPendientes(tareas);
    if (desde == null) await _finalizarPorGrupo(conPendientes);
    return conPendientes;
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

  /// Tareas en grupo: compañeros y plantas que ya registraron (con señal se descarga;
  /// sin señal se usa lo último guardado). Si falla, las tareas quedan como vienen del ERP.
  Future<List<Tarea>> _conGrupos(List<Tarea> tareas, {required bool enLinea}) async {
    if (!tareas.any((t) => t.requiereSeleccionPlanta)) return tareas;

    List<dynamic>? datos;
    if (enLinea) {
      try {
        datos = await _produccion.get(ApiConfig.gruposTareas) as List<dynamic>;
        await _cache.guardar(CacheDao.claveGrupos, datos);
      } on ApiException {
        datos = null; // backend-produccion no responde: se usa la copia
      }
    }
    datos ??= (await _cache.leer(CacheDao.claveGrupos))?.datos as List<dynamic>?;
    if (datos == null) return tareas;

    final porTarea = <int, Map<dynamic, dynamic>>{
      for (final g in datos.whereType<Map>()) (g['tareaId'] as num).toInt(): g,
    };
    return tareas.map((t) {
      final g = porTarea[t.id];
      if (g == null) return t;
      final plantas = (g['plantas'] as List<dynamic>? ?? const []).whereType<Map>();
      return t.conGrupo(
        companeros: [
          for (final c in (g['companeros'] as List<dynamic>? ?? const []).whereType<Map>())
            '${c['nombre']}',
        ],
        plantasDeCompaneros: {
          for (final p in plantas) (p['plantaId'] as num).toInt(): '${p['estudiante']}',
        },
        companerosRegistradas: {
          for (final p in plantas)
            if (p['estado'] != 'ANULADO') (p['plantaId'] as num).toInt(),
        },
      );
    }).toList();
  }

  /// En grupo, cuando un compañero registra la última planta, mi tarea (si registré
  /// alguna) también se puede finalizar: se encola y la sincronización la finaliza.
  Future<void> _finalizarPorGrupo(List<Tarea> tareas) async {
    final listas = tareas.where((t) =>
        t.esGrupal &&
        t.requiereSeleccionPlanta &&
        t.estado != 'FINALIZADA' &&
        !t.tieneAnulados &&
        t.plantasCompletas &&
        t.participo &&
        t.fotosFaltantes == 0 &&
        t.pendientesSync == 0);
    if (listas.isEmpty) return;
    for (final t in listas) {
      await _db.fotosPendientesDao.marcarPorFinalizar(t.id, DateTime.now());
    }
    unawaited(SincronizacionService.instancia.sincronizar());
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