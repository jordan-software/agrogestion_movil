import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../data/local/fotos_pendientes_dao.dart';
import '../../data/local/registros_pendientes_dao.dart';
import '../../data/services/sincronizacion_service.dart';

/// Aviso bajo el encabezado: registros y fotos guardados en el celular, envío en curso,
/// rechazos del servidor o datos mostrados sin conexión.
/// Se actualiza solo (Drift avisa cada vez que cambia la tabla).
class EstadoSincronizacion extends StatelessWidget {
  const EstadoSincronizacion({super.key, this.datosDesde});

  /// Si las tareas vienen de la copia local, cuándo se descargaron.
  final DateTime? datosDesde;

  String _plural(int n, String uno, String varios) => n == 1 ? '$n $uno' : '$n $varios';

  @override
  Widget build(BuildContext context) {
    final sync = SincronizacionService.instancia;
    final dao = AppDatabase.instancia.registrosPendientesDao;
    final FotosPendientesDao fotosDao = AppDatabase.instancia.fotosPendientesDao;

    return StreamBuilder<List<RegistroPendienteFila>>(
      stream: dao.vigilar(),
      builder: (context, snap) {
        final filas = snap.data ?? const <RegistroPendienteFila>[];
        final pendientes = filas.where((f) => !f.conError).length;
        final errores = filas.where((f) => f.conError).toList();

        return StreamBuilder<List<FotoPendienteFila>>(
          stream: fotosDao.vigilar(),
          builder: (context, snapFotos) {
            final fotos = snapFotos.data ?? const <FotoPendienteFila>[];
            final fotosEnCola = fotos.where((f) => f.estado == 'PENDIENTE').length;
            final fotosRechazadas = fotos.where((f) => f.estado == 'ERROR').toList();

            // «2 registros y 1 foto»
            final partes = [
              if (pendientes > 0) _plural(pendientes, 'registro', 'registros'),
              if (fotosEnCola > 0) _plural(fotosEnCola, 'foto', 'fotos'),
            ].join(' y ');

            return ValueListenableBuilder<EstadoSync>(
              valueListenable: sync.estado,
              builder: (context, estado, _) {
                if (estado == EstadoSync.sincronizando && partes.isNotEmpty) {
                  return _Aviso(
                    icono: Icons.cloud_upload_outlined,
                    color: AppColors.primary,
                    texto: 'Enviando $partes a la nube…',
                    cargando: true,
                  );
                }
                // Tarea en grupo: la planta ya la registró un compañero → reintentar no sirve,
                // se ofrece descartar ese registro (y sus fotos).
                final deCompanero =
                    errores.where((f) => (f.ultimoError ?? '').contains('ya la registró')).toList();
                if (deCompanero.isNotEmpty) {
                  final fila = deCompanero.first;
                  return _Aviso(
                    icono: Icons.group_outlined,
                    color: AppColors.error,
                    texto: 'No se envió tu registro: ${fila.ultimoError ?? ''}',
                    accion: 'Descartar',
                    onAccion: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('¿Descartar este registro?'),
                          content: const Text(
                            'Tu compañero ya registró esa planta. Se borrará tu registro '
                            'de ella y las fotos que tomaste para él.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              style: TextButton.styleFrom(foregroundColor: AppColors.error),
                              child: const Text('Descartar'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      await fotosDao.eliminarDeRegistro(fila.uuid);
                      await dao.eliminar(fila.uuid);
                    },
                  );
                }
                if (errores.isNotEmpty) {
                  return _Aviso(
                    icono: Icons.error_outline,
                    color: AppColors.error,
                    texto: '${_plural(errores.length, 'registro rechazado', 'registros rechazados')} '
                        'por el servidor: ${errores.first.ultimoError ?? ''}',
                    accion: 'Reintentar',
                    onAccion: () async {
                      await dao.reintentarErrores();
                      sync.sincronizar();
                    },
                  );
                }
                if (fotosRechazadas.isNotEmpty) {
                  return _Aviso(
                    icono: Icons.no_photography_outlined,
                    color: AppColors.error,
                    texto: '${_plural(fotosRechazadas.length, 'foto rechazada', 'fotos rechazadas')}: '
                        '${fotosRechazadas.first.ultimoError ?? ''}',
                    accion: 'Reintentar',
                    onAccion: () async {
                      await fotosDao.reintentarTodas();
                      sync.sincronizar();
                    },
                  );
                }
                if (partes.isNotEmpty) {
                  return _Aviso(
                    icono: Icons.cloud_off_outlined,
                    color: AppColors.tertiary,
                    texto: '$partes en el celular. '
                        'Se enviarán automáticamente al recuperar la conexión.',
                  );
                }
                if (datosDesde != null) {
                  return _Aviso(
                    icono: Icons.wifi_off_rounded,
                    color: AppColors.textoSecundario,
                    texto: 'Sin conexión · mostrando datos del '
                        '${DateFormat('d/MM HH:mm').format(datosDesde!)}',
                  );
                }
                return const SizedBox.shrink();
              },
            );
          },
        );
      },
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.icono,
    required this.color,
    required this.texto,
    this.cargando = false,
    this.accion,
    this.onAccion,
  });

  final IconData icono;
  final Color color;
  final String texto;
  final bool cargando;
  final String? accion;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (cargando)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
            )
          else
            Icon(icono, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w500),
            ),
          ),
          if (accion != null)
            TextButton(
              onPressed: onAccion,
              style: TextButton.styleFrom(foregroundColor: color),
              child: Text(accion!),
            ),
        ],
      ),
    );
  }
}
