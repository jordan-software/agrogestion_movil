import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../local/registros_pendientes_dao.dart';
import 'registros_service.dart';

enum EstadoSync { inactivo, sincronizando, sinConexion }

/// Sube a la nube los registros guardados en el celular.
/// Se ejecuta solo: al abrir la app, al volver a ella, al recargar
/// y cada vez que el celular recupera la conexión.
class SincronizacionService {
  SincronizacionService._();
  static final SincronizacionService instancia = SincronizacionService._();

  RegistrosPendientesDao get _dao => AppDatabase.instancia.registrosPendientesDao;
  final _registros = RegistrosService();

  /// Estado actual (para mostrarlo en pantalla).
  final estado = ValueNotifier<EstadoSync>(EstadoSync.inactivo);

  /// Avisa cuántos registros se subieron (la pantalla recarga las tareas).
  final _subidos = StreamController<int>.broadcast();
  Stream<int> get alSubir => _subidos.stream;

  StreamSubscription<bool>? _escuchaRed;
  Future<int>? _enCurso;

  /// Empieza a escuchar la conexión y sincroniza de una vez.
  void iniciar() {
    _escuchaRed ??= Conectividad.cambios.listen((hayRed) {
      if (hayRed) sincronizar();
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
      final pendientes = await _dao.listar(estado: 'PENDIENTE');
      if (pendientes.isEmpty) {
        estado.value = EstadoSync.inactivo;
        return 0;
      }
      if (!await Conectividad.hayRed()) {
        estado.value = EstadoSync.sinConexion;
        return 0;
      }

      estado.value = EstadoSync.sincronizando;
      var cortado = false;

      // Se suben en orden, del más antiguo al más nuevo.
      for (final p in pendientes) {
        try {
          await _registros.enviar(p.aRequest());
          await _dao.eliminar(p.uuid); // confirmado por el servidor
          subidos++;
        } on ApiException catch (e) {
          if (e.esTemporal || e.noAutorizado) {
            // Se fue la señal / servidor caído / sesión vencida:
            // se deja en cola y se reintenta más tarde.
            await _dao.sumarIntento(p.uuid, e.mensaje);
            cortado = true;
            break;
          }
          if (e.statusCode == 409) {
            // El servidor ya tiene ese registro: no hace falta subirlo.
            await _dao.eliminar(p.uuid);
            continue;
          }
          // 400/403/404: el servidor lo rechazó → queda marcado para revisarlo.
          await _dao.marcarError(p.uuid, e.mensaje);
        }
      }

      estado.value = cortado ? EstadoSync.sinConexion : EstadoSync.inactivo;
    } catch (_) {
      estado.value = EstadoSync.sinConexion;
    }

    if (subidos > 0) _subidos.add(subidos);
    return subidos;
  }
}