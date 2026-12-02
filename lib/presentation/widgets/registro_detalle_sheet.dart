import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/registro_historial.dart';
import '../../data/services/evidencias_service.dart';
import 'etapa_chip.dart';
import 'evidencia_tarea.dart';

/// Detalle de un registro: datos de la actividad, fotos, fechas, estado y ubicación.
/// Devuelve `true` si el estudiante tocó «Editar».
class RegistroDetalleSheet extends StatelessWidget {
  const RegistroDetalleSheet({super.key, required this.registro});

  final RegistroHistorial registro;

  static Future<bool?> mostrar(BuildContext context, RegistroHistorial registro) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.neutral,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RegistroDetalleSheet(registro: registro),
    );
  }

  String _fechaLarga(DateTime d) {
    final t = DateFormat("EEEE d 'de' MMMM, yyyy", 'es').format(d);
    return t[0].toUpperCase() + t.substring(1);
  }

  String _fechaHora(DateTime d) => DateFormat("d/MM/yyyy 'a las' HH:mm", 'es').format(d);

  String _estadoTarea(String? e) {
    switch (e) {
      case 'PENDIENTE':
        return 'Pendiente';
      case 'EN_PROCESO':
        return 'En proceso';
      case 'FINALIZADA':
        return 'Finalizada';
      case 'CANCELADA':
        return 'Cancelada';
      default:
        return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = registro;
    final alto = MediaQuery.sizeOf(context).height;
    final cortos = r.datos.where((d) => !d.esLargo).toList();
    final largos = r.datos.where((d) => d.esLargo).toList();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: alto * 0.9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ---------- encabezado
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borde,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    EtapaChip(etapa: r.etapa),
                    const Spacer(),
                    EstadoEnvioBadge(estado: r.estado),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  r.tipoTarea,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tarea #${r.tareaId}${r.id != null ? ' · Registro #${r.id}' : ''}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textoSecundario),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.borde),

          // ---------- contenido
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (r.estado == EstadoEnvio.pendiente)
                    const _Aviso(
                      icono: Icons.cloud_off_outlined,
                      color: AppColors.tertiary,
                      texto: 'Guardado en el celular. Se enviará automáticamente '
                          'cuando haya conexión.',
                    ),
                  if (r.estado == EstadoEnvio.rechazado)
                    _Aviso(
                      icono: Icons.error_outline,
                      color: AppColors.error,
                      texto: 'El servidor rechazó este registro: '
                          '${r.mensajeError ?? 'motivo desconocido'}',
                    ),
                  if (r.estado == EstadoEnvio.anulado)
                    _Aviso(
                      icono: Icons.block,
                      color: AppColors.error,
                      texto: 'El docente anuló este registro: '
                          '${r.mensajeError ?? 'sin motivo indicado'}. '
                          'Se corrige con un registro nuevo desde Tareas.',
                    ),

                  // Datos de la actividad
                  const _Seccion('Datos de la actividad'),
                  if (r.datos.isEmpty)
                    const Text(
                      'Sin datos para mostrar.',
                      style: TextStyle(color: AppColors.textoSecundario),
                    )
                  else
                    _Tarjeta(
                      children: [
                        for (final d in cortos) _Fila(etiqueta: d.etiqueta, valor: d.valorConUnidad),
                        for (final d in largos) _FilaLarga(etiqueta: d.etiqueta, valor: d.valor),
                      ],
                    ),

                  // Fotos de evidencia de la tarea (v13)
                  const _Seccion('Fotos de evidencia'),
                  _GaleriaFotos(registro: r),

                  // Fechas
                  const _Seccion('Fechas'),
                  _Tarjeta(
                    children: [
                      _Fila(etiqueta: 'Realizada', valor: _fechaLarga(r.fechaRealizacion)),
                      if (r.fechaFin != null)
                        _Fila(etiqueta: 'Fecha límite', valor: _fechaLarga(r.fechaFin!)),
                      _Fila(
                        etiqueta: r.local ? 'Guardada en el celular' : 'Recibida en el servidor',
                        valor: _fechaHora(r.fechaRegistro),
                      ),
                    ],
                  ),

                  // Estado
                  const _Seccion('Estado'),
                  _Tarjeta(
                    children: [
                      _Fila(
                        etiqueta: 'Cumplimiento',
                        valor: r.fueraDePlazo ? 'Con atraso' : 'A tiempo',
                        colorValor: r.fueraDePlazo ? AppColors.tertiary : AppColors.secondaryDark,
                      ),
                      _Fila(
                        etiqueta: 'Registro',
                        valor: EstadoEnvioBadge.texto(r.estado),
                        colorValor: EstadoEnvioBadge.color(r.estado),
                      ),
                      if (r.estadoTarea != null)
                        _Fila(etiqueta: 'Estado de la tarea', valor: _estadoTarea(r.estadoTarea)),
                    ],
                  ),

                  // Ubicación
                  const _Seccion('Ubicación'),
                  _Tarjeta(
                    children: [
                      _Fila(
                        etiqueta: 'Lote',
                        valor: r.loteNombre.isEmpty
                            ? r.loteCodigo
                            : '${r.loteCodigo} · ${r.loteNombre}',
                      ),
                      _Fila(etiqueta: 'Planta', valor: r.plantaCodigo ?? 'Todo el lote'),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---------- botón
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.borde)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  if (r.editable) ...[
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop(true),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Editar'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        child: const Text('Cerrar'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta del estado: Enviado / Validado / Anulado / Sin enviar / Rechazado.
class EstadoEnvioBadge extends StatelessWidget {
  const EstadoEnvioBadge({super.key, required this.estado});

  final EstadoEnvio estado;

  static String texto(EstadoEnvio e) {
    switch (e) {
      case EstadoEnvio.enviado:
        return 'Enviado';
      case EstadoEnvio.validado:
        return 'Validado';
      case EstadoEnvio.anulado:
        return 'Anulado';
      case EstadoEnvio.pendiente:
        return 'Sin enviar';
      case EstadoEnvio.rechazado:
        return 'Rechazado';
    }
  }

  static Color color(EstadoEnvio e) {
    switch (e) {
      case EstadoEnvio.enviado:
        return AppColors.secondaryDark;
      case EstadoEnvio.validado:
        return AppColors.primary;
      case EstadoEnvio.anulado:
        return AppColors.error;
      case EstadoEnvio.pendiente:
        return AppColors.tertiary;
      case EstadoEnvio.rechazado:
        return AppColors.error;
    }
  }

  static IconData icono(EstadoEnvio e) {
    switch (e) {
      case EstadoEnvio.enviado:
        return Icons.cloud_done_outlined;
      case EstadoEnvio.validado:
        return Icons.verified_outlined;
      case EstadoEnvio.anulado:
        return Icons.block;
      case EstadoEnvio.pendiente:
        return Icons.cloud_off_outlined;
      case EstadoEnvio.rechazado:
        return Icons.error_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = color(estado);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono(estado), size: 15, color: c),
        const SizedBox(width: 5),
        Text(
          texto(estado),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
        ),
      ],
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        texto.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: AppColors.textoSecundario,
        ),
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.borde),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.etiqueta, required this.valor, this.colorValor});

  final String etiqueta;
  final String valor;
  final Color? colorValor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              etiqueta,
              style: const TextStyle(fontSize: 13.5, color: AppColors.textoSecundario),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorValor ?? AppColors.texto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaLarga extends StatelessWidget {
  const _FilaLarga({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(fontSize: 13.5, color: AppColors.textoSecundario),
          ),
          const SizedBox(height: 4),
          Text(valor, style: const TextStyle(fontSize: 14, height: 1.4)),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.color, required this.texto});

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: TextStyle(color: color, fontSize: 13.5))),
        ],
      ),
    );
  }
}

/// Fotos del registro: las ya subidas (se tocan para verlas en grande) y las que
/// siguen en el celular esperando conexión.
/// - Registro de una planta: sus fotos + las generales de la tarea.
/// - Registro de todo el lote: las fotos de la tarea.
class _GaleriaFotos extends StatefulWidget {
  const _GaleriaFotos({required this.registro});

  final RegistroHistorial registro;

  @override
  State<_GaleriaFotos> createState() => _GaleriaFotosState();
}

class _GaleriaFotosState extends State<_GaleriaFotos> {
  late final Future<String?> _token = EvidenciasService().token();
  late final Stream<List<FotoPendienteFila>> _locales =
      AppDatabase.instancia.fotosPendientesDao.vigilarDeTarea(widget.registro.tareaId);

  @override
  Widget build(BuildContext context) {
    final r = widget.registro;
    final dePlanta = r.plantaCodigo != null;
    final subidas = r.fotos
        .where((f) => !dePlanta || f.registroId == null || f.registroId == r.id)
        .toList();

    return StreamBuilder<List<FotoPendienteFila>>(
      stream: _locales,
      builder: (context, snap) {
        final locales = (snap.data ?? const <FotoPendienteFila>[])
            .where((f) => f.estado != 'BORRADOR')
            .where((f) => dePlanta ? f.registroUuid == r.uuid : f.registroUuid == null)
            .toList();
        final visibles = subidas.where((f) => !f.oculta).length;

        if (subidas.isEmpty && locales.isEmpty) {
          return Text(
            r.fotosMinimas > 0
                ? 'Todavía no tiene fotos (la tarea pide ${r.fotosMinimas}).'
                : 'Sin fotos.',
            style: const TextStyle(color: AppColors.textoSecundario),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 72,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final f in subidas) MiniaturaEvidencia(foto: f, token: _token),
                  for (final f in locales) MiniaturaLocal(foto: f),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (visibles > 0) visibles == 1 ? '1 en la nube' : '$visibles en la nube',
                if (locales.isNotEmpty)
                  locales.length == 1
                      ? '1 en el celular (se enviará automáticamente)'
                      : '${locales.length} en el celular (se enviarán automáticamente)',
              ].join(' · '),
              style: const TextStyle(fontSize: 12.5, color: AppColors.textoSecundario),
            ),
            for (final f in subidas.where((f) => f.oculta))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'El docente ocultó una foto: ${f.motivoOcultar ?? 'sin motivo indicado'}',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.error),
                ),
              ),
          ],
        );
      },
    );
  }
}
