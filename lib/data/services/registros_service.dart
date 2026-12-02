import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/registros_pendientes_dao.dart';
import '../models/registro_request.dart';

/// Resultado de guardar un registro.
class ResultadoRegistro {
  const ResultadoRegistro({
    required this.finalizada,
    required this.fueraDePlazo,
    required this.registro,
    this.guardadoLocal = false,
    this.fotosFaltantes = 0,
    this.fotosNuevas = 0,
  });

  final bool finalizada; // la tarea quedó FINALIZADA
  final bool fueraDePlazo; // se registró después de la fecha límite
  final RegistroRequest registro; // lo que se envió (planta, insumos...)
  final bool guardadoLocal; // sin conexión: quedó en el celular
  final int fotosFaltantes; // v13: el ERP no finalizó porque faltan fotos de evidencia
  final int fotosNuevas; // fotos tomadas en el formulario (subidas o en cola)

  ResultadoRegistro conFotosNuevas(int cantidad) => ResultadoRegistro(
        finalizada: finalizada,
        fueraDePlazo: fueraDePlazo,
        registro: registro,
        guardadoLocal: guardadoLocal,
        fotosFaltantes: fotosFaltantes,
        fotosNuevas: cantidad,
      );
}

class RegistrosService {
  RegistrosService({ApiClient? api, AppDatabase? db})
      : _api = api ?? ApiClient(baseUrl: ApiConfig.produccionUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _api;
  final AppDatabase _db;

  RegistrosPendientesDao get _pendientes => _db.registrosPendientesDao;

  /// Con conexión → backend-produccion · sin conexión (o servidor caído) → SQLite.
  Future<ResultadoRegistro> crear(RegistroRequest registro) async {
    if (!await Conectividad.hayRed()) return _guardarLocal(registro);

    try {
      return await enviar(registro);
    } on ApiException catch (e) {
      if (e.esTemporal) return _guardarLocal(registro);
      rethrow; // error de datos (400, 403, 409...): se muestra en el formulario
    }
  }

  /// POST /movil/registros (también lo usa la sincronización).
  Future<ResultadoRegistro> enviar(RegistroRequest registro) async {
    final resp = await _api.post(ApiConfig.registros, registro.toJson());
    final datos = resp is Map ? resp : const {};
    return ResultadoRegistro(
      finalizada: datos['estadoTarea'] == 'FINALIZADA',
      fueraDePlazo: datos['fueraDePlazo'] == true,
      registro: registro,
      fotosFaltantes: (datos['fotosFaltantes'] as num?)?.toInt() ?? 0,
    );
  }

  Future<ResultadoRegistro> _guardarLocal(RegistroRequest registro) async {
    if (await _pendientes.existe(registro.tareaId, registro.plantaId)) {
      throw const ApiException(
        'Ya registraste esta actividad. Está guardada en el celular '
        'y se enviará cuando haya conexión.',
      );
    }
    await _pendientes.insertar(registro);
    return ResultadoRegistro(
      finalizada: false,
      fueraDePlazo: false,
      registro: registro,
      guardadoLocal: true,
    );
  }
}