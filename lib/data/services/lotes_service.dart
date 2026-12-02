import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../models/planta_mapa.dart';

/// Plantas de cada lote para el mapa de la tarea. Se guardan en el celular para
/// poder ver el mapa sin conexión (se descargan al cargar las tareas).
class LotesService {
  LotesService({ApiClient? api, AppDatabase? db})
      : _api = api ?? ApiClient(baseUrl: ApiConfig.erpUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _api;
  final AppDatabase _db;

  static String _clave(int loteId) => 'plantas_lote_$loteId';

  /// Plantas del lote: del servidor si hay señal; si no, la última copia guardada.
  /// Devuelve una lista vacía si no hay ni conexión ni copia.
  Future<List<PlantaMapa>> plantas(int loteId) async {
    try {
      return await descargar(loteId);
    } on ApiException catch (e) {
      if (!e.esTemporal && !e.sinConexion) rethrow;
      final copia = await _db.cacheDao.leer(_clave(loteId));
      final datos = copia?.datos;
      if (datos is! List) return const [];
      return datos.whereType<Map<String, dynamic>>().map(PlantaMapa.fromJson).toList();
    }
  }

  /// GET /agronomia/lotes/:id/plantas y lo guarda en el celular.
  Future<List<PlantaMapa>> descargar(int loteId) async {
    final resp = await _api.get('/lotes/$loteId/plantas');
    final lista = (resp as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PlantaMapa.fromJson)
        .toList();
    await _db.cacheDao.guardar(_clave(loteId), lista.map((p) => p.toJson()).toList());
    return lista;
  }

  /// Descarga de una vez los mapas de varios lotes (al cargar las tareas, con señal).
  Future<void> precargar(Iterable<int> loteIds) async {
    for (final id in loteIds.toSet()) {
      try {
        await descargar(id);
      } catch (_) {
        // Si falla, se intentará la próxima vez; el mapa usa la copia anterior.
      }
    }
  }
}
