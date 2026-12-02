import 'package:intl/intl.dart';

import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/cache_dao.dart';
import '../local/registros_pendientes_dao.dart';
import '../models/campo_formulario.dart';
import '../models/registro_historial.dart';
import '../models/tarea.dart';

class ResultadoHistorial {
  const ResultadoHistorial({
    required this.registros,
    required this.desde,
    required this.hasta,
    this.datosDesde,
    this.sinDatosDelServidor = false,
  });

  final List<RegistroHistorial> registros;
  final DateTime desde;
  final DateTime hasta;

  /// Si se mostró la copia local: cuándo se descargó (null = datos frescos).
  final DateTime? datosDesde;

  /// Sin conexión y sin copia guardada de ese rango.
  final bool sinDatosDelServidor;
}

/// HU03 – Historial de tareas realizadas, por rango de fechas.
/// Junta lo que está en la nube con lo que sigue guardado en el celular.
class HistorialService {
  HistorialService({ApiClient? api, AppDatabase? db})
      : _api = api ?? ApiClient(baseUrl: ApiConfig.produccionUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _api;
  final AppDatabase _db;

  CacheDao get _cache => _db.cacheDao;
  RegistrosPendientesDao get _pendientes => _db.registrosPendientesDao;

  static String _fecha(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<ResultadoHistorial> obtener({required DateTime desde, required DateTime hasta}) async {
    final d = _fecha(desde);
    final h = _fecha(hasta);
    final clave = 'historial_${d}_$h';

    List<dynamic>? datos;
    DateTime? copiaDel;

    // 1. Servidor (si hay red); si no, la última copia guardada de ese rango
    if (await Conectividad.hayRed()) {
      try {
        final resp = await _api.get('${ApiConfig.historial}?desde=$d&hasta=$h');
        datos = (resp is Map ? resp['registros'] : resp) as List<dynamic>;
        await _cache.guardar(clave, datos);
        await _cache.limpiarHistorialesViejos();
      } on ApiException catch (e) {
        if (!e.esTemporal) rethrow;
      }
    }
    if (datos == null) {
      final cache = await _cache.leer(clave);
      if (cache != null) {
        datos = cache.datos as List<dynamic>;
        copiaDel = cache.actualizadoEn;
      }
    }

    final remotos = (datos ?? const [])
        .map((e) => RegistroHistorial.fromJson(e as Map<String, dynamic>))
        .toList();

    // 2. Registros que siguen en el celular, dentro del mismo rango (sin repetir)
    final yaEnNube = remotos.map((r) => r.uuid).whereType<String>().toSet();
    final locales = (await _registrosLocales()).where((r) {
      if (yaEnNube.contains(r.uuid)) return false;
      final dia = DateTime(r.fechaRealizacion.year, r.fechaRealizacion.month, r.fechaRealizacion.day);
      return !dia.isBefore(DateTime(desde.year, desde.month, desde.day)) &&
          !dia.isAfter(DateTime(hasta.year, hasta.month, hasta.day));
    });

    // 3. Más recientes primero
    final todos = [...locales, ...remotos]
      ..sort((a, b) {
        final porDia = b.fechaRealizacion.compareTo(a.fechaRealizacion);
        return porDia != 0 ? porDia : b.fechaRegistro.compareTo(a.fechaRegistro);
      });

    return ResultadoHistorial(
      registros: todos,
      desde: desde,
      hasta: hasta,
      datosDesde: copiaDel,
      sinDatosDelServidor: datos == null,
    );
  }

  // ------------------------------------------------------------ internos

  /// Convierte las filas de registros_pendientes en elementos del historial,
  /// usando la copia local de las tareas (tipo, lote, plantas y etiquetas).
  Future<List<RegistroHistorial>> _registrosLocales() async {
    final filas = await _pendientes.listar();
    if (filas.isEmpty) return const [];

    final tareas = <int, Tarea>{};
    final cacheTareas = await _cache.leer(CacheDao.claveTareas);
    if (cacheTareas?.datos is List) {
      for (final e in cacheTareas!.datos as List) {
        final t = Tarea.fromJson(e as Map<String, dynamic>);
        tareas[t.id] = t;
      }
    }

    final resultado = <RegistroHistorial>[];
    for (final f in filas) {
      final t = tareas[f.tareaId];

      // Código de la planta: de la lista de plantas de la tarea
      String? planta = t?.plantaCodigo;
      if (t != null && f.plantaId != null) {
        for (final p in t.plantas) {
          if (p.id == f.plantaId) planta = p.codigo;
        }
      }

      resultado.add(
        RegistroHistorial(
          uuid: f.uuid,
          estado: f.conError ? EstadoEnvio.rechazado : EstadoEnvio.pendiente,
          fechaRealizacion: f.fechaRealizacion,
          fechaRegistro: f.creadoEn,
          fueraDePlazo: t != null &&
              DateTime(f.fechaRealizacion.year, f.fechaRealizacion.month, f.fechaRealizacion.day)
                  .isAfter(t.fechaFin),
          tareaId: f.tareaId,
          tipoTarea: t?.tipoTarea ?? 'Tarea #${f.tareaId}',
          etapa: t?.etapa ?? Etapa.otra,
          fechaFin: t?.fechaFin,
          loteCodigo: t?.loteNombre ?? '',
          loteNombre: '',
          plantaCodigo: planta,
          plantaId: f.plantaId,
          datos: t == null ? const [] : _datosLocales(t, f.valoresMapa),
          mensajeError: f.conError ? f.ultimoError : null,
        ),
      );
    }
    return resultado;
  }

  /// Traduce {columna: valor} a "Etiqueta: valor" con los campos de la tarea (ERP).
  List<DatoRegistro> _datosLocales(Tarea tarea, Map<String, Object> valores) {
    final datos = <DatoRegistro>[];
    for (final campo in tarea.formulario) {
      final valor = valores[campo.campo];
      if (valor == null) continue;

      String texto = '$valor';
      if (campo.tipo == TipoCampo.opciones) {
        for (final op in campo.opciones) {
          if (op.valor == valor) texto = op.etiqueta;
        }
      } else if (campo.tipo == TipoCampo.decimal && valor is num) {
        texto = NumberFormat.decimalPattern('es').format(valor);
      }

      datos.add(DatoRegistro(
        etiqueta: campo.etiqueta,
        valor: texto,
        unidad: campo.unidad,
        clave: campo.campo, // para poder editarlo
        crudo: '$valor',
      ));
    }

    // Observaciones del estudiante (columna descripcion)
    final observaciones = valores['descripcion'];
    if (observaciones != null && '$observaciones'.trim().isNotEmpty) {
      datos.add(DatoRegistro(
        etiqueta: 'Observaciones',
        valor: '$observaciones',
        esLargo: true,
        clave: 'observaciones',
        crudo: '$observaciones',
      ));
    }
    return datos;
  }
}