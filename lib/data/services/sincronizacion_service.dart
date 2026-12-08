import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/fotos_pendientes_dao.dart';
import '../local/registros_pendientes_dao.dart';
import 'evidencias_service.dart';
import 'registros_service.dart';

enum EstadoSync { inactivo, sincronizando, sinConexion }

/// Sube a la nube lo guardado en el celular: registros y fotos de evidencia.
/// Se ejecuta solo: al abrir la app, al volver a ella, al recargar,
/// al tomar una foto y cada vez que el celular recupera la conexión.
///
/// Orden (contrato v13 del ERP):
///  1. Fotos de la tarea   → ya pueden subir: la tarea existe en el ERP.
///  2. Registros            → al llegar el de la última planta, la tarea se finaliza sola
///                            (las fotos ya están arriba).
///  3. Fotos de una planta  → después de su registro (si no, el ERP responde 404).
///  4. Finalizar            → tareas a las que se les subió una foto después del registro.
class SincronizacionService {
  SincronizacionService._();
  static final SincronizacionService instancia = SincronizacionService._();

  RegistrosPendientesDao get _registrosDao => AppDatabase.instancia.registrosPendientesDao;
  FotosPendientesDao get _fotosDao => AppDatabase.instancia.fotosPendientesDao;
  final _registros = RegistrosService();
  final _evidencias = EvidenciasService();

  /// Estado actual (para mostrarlo en pantalla).
  final estado = ValueNotifier<EstadoSync>(EstadoSync.inactivo);

  /// Avisa cuántas cosas se subieron (la pantalla recarga las tareas).
  final _subidos = StreamController<int>.broadcast();
  Stream<int> get alSubir => _subidos.stream;

  StreamSubscription<bool>? _escuchaRed;
  Future<int>? _enCurso;

  /// Empieza a escuchar la conexión y sincroniza de una vez.
  void iniciar() {
    // Fotos de un formulario que nunca se guardó (la app se cerró con él abierto)
    _fotosDao.descartarBorradores();
    EvidenciasService.limpiarCopias(); // copias de fotos ya subidas de hace más de 60 días
    _escuchaRed ??= Conectividad.cambios.listen((hayRed) async {
      if (!hayRed) return;
      await _fotosDao.quitarEsperas(); // volvió la señal: no esperar los 10 min
      sincronizar();
    });
    sincronizar();
  }

  /// Al cerrar sesión.
  Future<void> detener() async {
    await _escuchaRed?.cancel();
    _escuchaRed = null;
  }

  /// Si ya se está sincronizando, devuelve esa misma ejecución (no se duplica).
  Future<int> sincronizar() {
    return _enCurso ??= _sincronizar().whenComplete(() => _enCurso = null);
  }

  Future<int> _sincronizar() async {
    var subidos = 0;
    try {
      final registros = await _registrosDao.listar(estado: 'PENDIENTE');
      final fotosTarea = await _fotosDao.listasParaSubir(conRegistro: false);
      final porFinalizar = await _fotosDao.porFinalizar();
      final hayFotosDePlanta = (await _fotosDao.listasParaSubir(conRegistro: true)).isNotEmpty;

      if (registros.isEmpty && fotosTarea.isEmpty && porFinalizar.isEmpty && !hayFotosDePlanta) {
        estado.value = EstadoSync.inactivo;
        return 0;
      }
      if (!await Conectividad.hayRed()) {
        estado.value = EstadoSync.sinConexion;
        return 0;
      }

      estado.value = EstadoSync.sincronizando;

      // 1. Fotos de la tarea
      final fotos = await _subirFotos(fotosTarea);
      subidos += fotos.subidos;
      var cortado = fotos.cortado;

      // 2. Registros, del más antiguo al más nuevo
      if (!cortado) {
        final (n, corte) = await _subirRegistros(registros);
        subidos += n;
        cortado = corte;
      }

      // 3. Fotos de una planta (su registro ya debería estar arriba)
      if (!cortado) {
        final dePlanta = await _subirFotos(await _fotosDao.listasParaSubir(conRegistro: true));
        subidos += dePlanta.subidos;
        cortado = dePlanta.cortado;
      }

      // 4. Finalizar las tareas que ya tienen todo arriba
      if (!cortado) {
        final (n, corte) = await _finalizarTareas();
        subidos += n;
        cortado = corte;
      }

      estado.value = cortado ? EstadoSync.sinConexion : EstadoSync.inactivo;
    } catch (_) {
      estado.value = EstadoSync.sinConexion;
    }

    if (subidos > 0) _subidos.add(subidos);
    return subidos;
  }

  // ------------------------------------------------------------ registros

  Future<(int, bool)> _subirRegistros(List<RegistroPendienteFila> pendientes) async {
    var subidos = 0;
    for (final p in pendientes) {
      try {
        await _registros.enviar(p.aRequest());
        await _registrosDao.eliminar(p.uuid); // confirmado por el servidor
        subidos++;
      } on ApiException catch (e) {
        if (e.esTemporal || e.noAutorizado) {
          // Se fue la señal / servidor caído / sesión vencida: se reintenta más tarde.
          await _registrosDao.sumarIntento(p.uuid, e.mensaje);
          return (subidos, true);
        }
        if (e.codigo == 'PLANTA_DE_COMPANERO') {
          // Tarea en grupo: un compañero registró esa planta primero. Se avisa al
          // estudiante (no se borra solo) y sus fotos dejan de intentar subirse.
          await _registrosDao.marcarError(p.uuid, e.mensaje);
          await _fotosDao.marcarErrorDeRegistro(p.uuid, e.mensaje);
          continue;
        }
        if (e.statusCode == 409) {
          // El servidor ya tiene ese registro: no hace falta subirlo.
          await _registrosDao.eliminar(p.uuid);
          continue;
        }
        // 400/403/404: el servidor lo rechazó → queda marcado para revisarlo.
        await _registrosDao.marcarError(p.uuid, e.mensaje);
      }
    }
    return (subidos, false);
  }

  // ------------------------------------------------------------ fotos

  Future<({int subidos, bool cortado})> _subirFotos(List<FotoPendienteFila> fotos) async {
    var subidos = 0;
    for (final foto in fotos) {
      try {
        await _evidencias.subir(foto); // 201 nueva · 200 ya estaba (mismo uuid)
        // recién ahora sale de la cola (queda una copia para verla sin internet)
        await _fotosDao.eliminar(foto.uuid, conservarCopia: true);
        await _fotosDao.marcarPorFinalizar(foto.tareaId, foto.tomadaEn);
        subidos++;
      } on ApiException catch (e) {
        final codigo = e.statusCode;
        if (e.sinConexion || e.noAutorizado || (codigo ?? 0) >= 500) {
          // Sin señal, servidor caído o sesión vencida: se corta y se reintenta luego.
          await _fotosDao.posponer(foto, e.mensaje);
          return (subidos: subidos, cortado: true);
        }
        if (codigo == 404 || codigo == 429) {
          // 404: el registro de esa planta aún no llega · 429: demasiadas seguidas.
          await _fotosDao.posponer(foto, e.mensaje);
          continue;
        }
        if (codigo == 410) {
          // El archivo ya no está en el celular: no hay nada que subir.
          await _fotosDao.eliminar(foto.uuid);
          continue;
        }
        // 400, 403, 409, 413, 415, 422: el ERP la rechazó → se muestra al estudiante.
        await _fotosDao.marcarError(foto.uuid, e.mensaje);
      }
    }
    return (subidos: subidos, cortado: false);
  }

  // ------------------------------------------------------------ finalizar

  Future<(int, bool)> _finalizarTareas() async {
    var finalizadas = 0;
    final pendientes = await _registrosDao.listar(estado: 'PENDIENTE');

    for (final t in await _fotosDao.porFinalizar()) {
      // Si todavía hay registros o fotos de esa tarea en el celular, se espera.
      if (pendientes.any((p) => p.tareaId == t.tareaId)) continue;
      if (await _fotosDao.hayPendientesDeTarea(t.tareaId)) continue;

      try {
        final r = await _evidencias.finalizar(t.tareaId, t.fecha);
        await _fotosDao.quitarPorFinalizar(t.tareaId);
        if (r.finalizada) finalizadas++;
        // Si aún faltan fotos, el estudiante lo ve en la tarjeta; al subir otra, se intenta de nuevo.
      } on ApiException catch (e) {
        if (e.esTemporal || e.noAutorizado) return (finalizadas, true);
        // 409 = faltan plantas por registrar (se finaliza sola con el último registro)
        // 400/403/404 = no corresponde: se deja de intentar.
        await _fotosDao.quitarPorFinalizar(t.tareaId);
      }
    }
    return (finalizadas, false);
  }
}
