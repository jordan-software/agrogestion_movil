import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/tarea.dart';
import 'etapa_chip.dart';
import 'etiqueta_local.dart';

/// Tarjeta de una tarea asignada (viene del ERP agronómico).
class TareaCard extends StatelessWidget {
  const TareaCard({
    super.key,
    required this.tarea,
    required this.onRealizar,
    required this.onTomarFoto,
  });

  final Tarea tarea;
  final VoidCallback onRealizar;
  /// v13: solo se usa cuando ya registró todo y falta la foto (las fotos se toman en el formulario).
  final VoidCallback onTomarFoto;

  String _fechaTexto() {
    final f = DateFormat('d MMM', 'es');
    final mismoDia = DateUtils.isSameDay(tarea.fechaInicio, tarea.fechaFin);
    final fechas = mismoDia
        ? f.format(tarea.fechaFin)
        : '${f.format(tarea.fechaInicio)} – ${f.format(tarea.fechaFin)}';
    final horas = tarea.horaInicio != null && tarea.horaFin != null
        ? ' · ${tarea.horaInicio}–${tarea.horaFin}'
        : '';
    return '$fechas$horas';
  }

  String _plantasTexto() {
    if (!tarea.requiereSeleccionPlanta) return 'Todo el lote';
    if (tarea.plantas.length == 1) return 'Planta ${tarea.plantas.first.codigo}';
    return '${tarea.plantas.length} plantas';
  }

  String? _insumosTexto() {
    if (tarea.insumos.isEmpty) return null;
    final numero = NumberFormat.decimalPattern('es');
    return tarea.insumos.map((i) {
      final cantidad = i.planificado == null ? '' : ' (${numero.format(i.planificado)} ${i.unidad})';
      return '${i.nombre}$cantidad';
    }).join(' · ');
  }

  Color _colorBorde(bool esVencida) {
    if (tarea.tieneAnulados) return AppColors.error.withValues(alpha: 0.55);
    if (tarea.registradaLocalmente) return AppColors.tertiary.withValues(alpha: 0.55);
    if (esVencida) return AppColors.error.withValues(alpha: 0.35);
    return AppColors.borde;
  }

  @override
  Widget build(BuildContext context) {
    final observacion = tarea.observacion?.trim() ?? '';
    final mostrarObservacion = observacion.isNotEmpty && observacion != tarea.titulo;
    final esVencida = tarea.situacion == Situacion.vencida;
    final insumos = _insumosTexto();
    final resaltada = tarea.registradaLocalmente || tarea.tieneAnulados;

    return Opacity(
      opacity: tarea.realizada && !tarea.registradaLocalmente ? 0.85 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _colorBorde(esVencida),
            width: resaltada ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                EtapaChip(etapa: tarea.etapa),
                const SizedBox(width: 8),
                _PrioridadBadge(prioridad: tarea.prioridad),
                const Spacer(),
                _SituacionBadge(tarea: tarea),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tarea.titulo,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (mostrarObservacion) ...[
              const SizedBox(height: 4),
              Text(
                observacion,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, color: AppColors.textoSecundario, height: 1.35),
              ),
            ],
            if (tarea.tieneAnulados) ...[
              const SizedBox(height: 12),
              _AvisoAnulado(tarea: tarea),
            ],
            const SizedBox(height: 12),
            _Dato(icono: Icons.grid_view_rounded, texto: tarea.loteNombre),
            const SizedBox(height: 6),
            _Dato(icono: Icons.park_outlined, texto: _plantasTexto()),
            if (tarea.esGrupal) ...[
              const SizedBox(height: 6),
              _Dato(icono: Icons.group_outlined, texto: 'En grupo con ${tarea.companeros.join(', ')}'),
            ],
            const SizedBox(height: 6),
            _Dato(
              icono: Icons.event_outlined,
              texto: esVencida ? '${_fechaTexto()} · Vencida' : _fechaTexto(),
              color: esVencida ? AppColors.error : null,
            ),
            if (insumos != null) ...[
              const SizedBox(height: 6),
              _Dato(icono: Icons.inventory_2_outlined, texto: insumos),
            ],
            if (tarea.requiereSeleccionPlanta && tarea.totalPlantas > 1) ...[
              const SizedBox(height: 12),
              _Progreso(registradas: tarea.registradas, total: tarea.totalPlantas),
              if (tarea.esGrupal) ...[
                const SizedBox(height: 4),
                Text(
                  'Registradas por ti: ${tarea.registradasPropias} · '
                  'por tus compañeros: ${tarea.registradas - tarea.registradasPropias}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
                ),
              ],
            ],
            if (tarea.grupoSinMi) ...[
              const SizedBox(height: 8),
              const _Dato(
                icono: Icons.info_outline,
                texto: 'Tus compañeros ya registraron todas las plantas. '
                    'Como no registraste ninguna, tu tarea queda sin terminar.',
                color: AppColors.tertiary,
              ),
            ],
            if (esVencida && !tarea.tieneAnulados) ...[
              const SizedBox(height: 8),
              _Dato(
                icono: Icons.info_outline,
                texto: 'Venció el ${DateFormat('d/MM').format(tarea.fechaFin)}. '
                    'Aún puedes registrarla: quedará con atraso.',
                color: AppColors.tertiary,
              ),
            ],
            if (tarea.realizada && tarea.fueraDePlazo) ...[
              const SizedBox(height: 8),
              const _Dato(
                icono: Icons.schedule,
                texto: 'Realizada con atraso',
                color: AppColors.tertiary,
              ),
            ],
            // v13: las fotos se toman en el formulario; aquí solo se avisa si falta la evidencia
            if (tarea.faltaSoloEvidencia) ...[
              const SizedBox(height: 12),
              _AvisoEvidencia(tarea: tarea),
            ],
            if (tarea.registradaLocalmente) ...[
              const SizedBox(height: 12),
              EtiquetaLocal(
                cantidad: tarea.pendientesSync,
                esLote: tarea.requiereSeleccionPlanta,
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(width: double.infinity, height: 46, child: _boton(esVencida)),
          ],
        ),
      ),
    );
  }

  Widget _boton(bool esVencida) {
    if (tarea.realizada) {
      return OutlinedButton.icon(
        onPressed: null,
        icon: Icon(
          tarea.registradaLocalmente ? Icons.cloud_off_outlined : Icons.check_circle_outline,
          size: 20,
        ),
        label: Text(tarea.registradaLocalmente ? 'Realizada · sin enviar' : 'Realizada'),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }

    // Tarea en grupo que el grupo terminó sin mí: ya no queda planta por registrar
    if (tarea.grupoSinMi && !tarea.tieneAnulados) {
      return OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.group_outlined, size: 20),
        label: const Text('Completada por tu grupo'),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }

    // El docente anuló un registro: se corrige con un registro nuevo
    if (tarea.tieneAnulados) {
      return FilledButton.icon(
        onPressed: onRealizar,
        icon: const Icon(Icons.edit_note_rounded, size: 20),
        label: const Text('Corregir'),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.error,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }

    // Ya registró todas las plantas: solo falta la foto de evidencia
    if (tarea.faltaSoloEvidencia) {
      return FilledButton.icon(
        onPressed: onTomarFoto,
        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
        label: Text(
          tarea.fotosFaltantes == 1
              ? 'Tomar foto de evidencia'
              : 'Tomar fotos de evidencia (faltan ${tarea.fotosFaltantes})',
        ),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }

    String texto;
    if (tarea.enProgreso) {
      texto = 'Continuar (${tarea.registradas}/${tarea.totalPlantas})';
    } else if (esVencida) {
      texto = 'Realizar · con atraso';
    } else {
      texto = 'Realizar';
    }

    return FilledButton.icon(
      onPressed: onRealizar,
      icon: Icon(esVencida ? Icons.schedule : Icons.edit_outlined, size: 18),
      label: Text(texto),
      style: FilledButton.styleFrom(
        backgroundColor: esVencida ? AppColors.tertiary : AppColors.primary,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// Prioridad que puso el docente en el ERP.
class _PrioridadBadge extends StatelessWidget {
  const _PrioridadBadge({required this.prioridad});

  final Prioridad prioridad;

  @override
  Widget build(BuildContext context) {
    late final String texto;
    late final Color color;
    switch (prioridad) {
      case Prioridad.alta:
        texto = 'Alta';
        color = AppColors.error;
        break;
      case Prioridad.media:
        texto = 'Media';
        color = AppColors.tertiary;
        break;
      case Prioridad.baja:
        texto = 'Baja';
        color = AppColors.secondaryDark;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_outlined, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            texto,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

/// Aviso rojo: el docente anuló uno o más registros y hay que corregirlos.
class _AvisoAnulado extends StatelessWidget {
  const _AvisoAnulado({required this.tarea});

  final Tarea tarea;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.report_outlined, size: 18, color: AppColors.error),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'El docente anuló tu registro. Corrígelo con un registro nuevo.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          for (final a in tarea.anulados) ...[
            const SizedBox(height: 6),
            Text(
              '${a.plantaCodigo != null ? 'Planta ${a.plantaCodigo}: ' : ''}'
              '${a.motivo ?? 'Sin motivo indicado'}',
              style: const TextStyle(fontSize: 13, color: AppColors.error),
            ),
          ],
        ],
      ),
    );
  }
}

/// Barra de avance para tareas con varias plantas: "2 de 3 plantas".
class _Progreso extends StatelessWidget {
  const _Progreso({required this.registradas, required this.total});

  final int registradas;
  final int total;

  @override
  Widget build(BuildContext context) {
    final valor = total == 0 ? 0.0 : (registradas / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Plantas registradas',
              style: TextStyle(fontSize: 12.5, color: AppColors.textoSecundario),
            ),
            const Spacer(),
            Text(
              '$registradas de $total',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: valor,
            minHeight: 6,
            backgroundColor: AppColors.borde,
            color: AppColors.secondary,
          ),
        ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textoSecundario;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 16, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(texto, style: TextStyle(fontSize: 13.5, color: c))),
      ],
    );
  }
}

/// Etiqueta de situación: Pendiente / En progreso / Por corregir / Realizada / Vencida.
class _SituacionBadge extends StatelessWidget {
  const _SituacionBadge({required this.tarea});

  final Tarea tarea;

  @override
  Widget build(BuildContext context) {
    late final String texto;
    late final Color color;
    late final IconData icono;

    switch (tarea.situacion) {
      case Situacion.realizada:
        texto = 'Realizada';
        color = AppColors.secondaryDark;
        icono = Icons.check_circle;
        break;
      case Situacion.vencida:
        texto = tarea.tieneAnulados ? 'Por corregir' : 'Vencida';
        color = AppColors.error;
        icono = tarea.tieneAnulados ? Icons.report_outlined : Icons.error;
        break;
      case Situacion.pendiente:
        if (tarea.tieneAnulados) {
          texto = 'Por corregir';
          color = AppColors.error;
          icono = Icons.report_outlined;
        } else if (tarea.faltaSoloEvidencia) {
          texto = 'Falta evidencia';
          color = AppColors.tertiary;
          icono = Icons.photo_camera_outlined;
        } else {
          texto = tarea.enProgreso ? 'En progreso' : 'Pendiente';
          color = AppColors.tertiary;
          icono = tarea.enProgreso ? Icons.timelapse : Icons.radio_button_unchecked;
        }
        break;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 14, color: color),
        const SizedBox(width: 5),
        Text(
          texto,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    );
  }
}
/// Ya registró todo, pero falta la foto de evidencia (p. ej. el docente ocultó una).
class _AvisoEvidencia extends StatelessWidget {
  const _AvisoEvidencia({required this.tarea});

  final Tarea tarea;

  @override
  Widget build(BuildContext context) {
    final ocultas = tarea.fotosOcultas;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borde),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.tertiary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              ocultas.isNotEmpty
                  ? 'El docente ocultó una foto: ${ocultas.last.motivoOcultar ?? 'sin motivo indicado'}. '
                      'Toma otra para completar la tarea (Fotos: ${tarea.fotosTotales} de ${tarea.fotosMinimas}).'
                  : 'Falta la foto de evidencia para completar la tarea '
                      '(Fotos: ${tarea.fotosTotales} de ${tarea.fotosMinimas}).',
              style: const TextStyle(fontSize: 13, color: AppColors.texto),
            ),
          ),
        ],
      ),
    );
  }
}
