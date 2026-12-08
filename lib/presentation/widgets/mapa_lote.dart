import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/planta_mapa.dart';
import '../../data/models/tarea.dart';
import '../../data/services/lotes_service.dart';
import 'etapa_chip.dart';

/// Mapa del lote en la tarea: cuadrícula con las plantas que marcó el docente
/// resaltadas (color de la etapa), las ya registradas con ✓, las anuladas con
/// borde rojo, las de un compañero (tarea en grupo) con su ícono, el resto en gris y las
/// inactivas con ×. Tocar una planta marcada la elige.
class MapaLote extends StatefulWidget {
  const MapaLote({
    super.key,
    required this.tarea,
    this.seleccionada,
    this.onElegir,
    this.onCargado,
    this.elegibles,
  });

  final Tarea tarea;
  final int? seleccionada;

  /// null = solo mirar (no se puede elegir).
  final ValueChanged<int>? onElegir;

  /// Avisa si hay mapa para dibujar (false = lote sin filas/columnas o sin datos:
  /// el formulario vuelve a mostrar la lista de plantas).
  final ValueChanged<bool>? onCargado;

  /// Plantas que se pueden tocar (al editar: las ya registradas que aún se pueden corregir).
  /// null = las que faltan por registrar.
  final Set<int>? elegibles;

  @override
  State<MapaLote> createState() => _MapaLoteState();
}

class _MapaLoteState extends State<MapaLote> {
  late final Future<List<PlantaMapa>> _plantas = _cargar();

  Future<List<PlantaMapa>> _cargar() async {
    List<PlantaMapa> plantas;
    try {
      plantas = await LotesService().plantas(widget.tarea.loteId);
    } catch (_) {
      plantas = const []; // sin mapa: queda la lista desplegable
    }
    if (mounted) widget.onCargado?.call(plantas.any((p) => p.ubicada));
    return plantas;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PlantaMapa>>(
      future: _plantas,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final ubicadas = (snap.data ?? const <PlantaMapa>[]).where((p) => p.ubicada).toList();
        // Lotes antiguos sin fila/columna, o sin datos guardados: no se dibuja
        if (ubicadas.isEmpty) return const SizedBox.shrink();
        return _Cuadricula(
          tarea: widget.tarea,
          plantas: ubicadas,
          seleccionada: widget.seleccionada,
          onElegir: widget.onElegir,
          elegibles: widget.elegibles,
        );
      },
    );
  }
}

enum _Estado { pendiente, registrada, companero, anulada, noMarcada, inactiva }

class _Cuadricula extends StatelessWidget {
  const _Cuadricula({
    required this.tarea,
    required this.plantas,
    required this.seleccionada,
    required this.onElegir,
    this.elegibles,
  });

  final Tarea tarea;
  final List<PlantaMapa> plantas;
  final int? seleccionada;
  final ValueChanged<int>? onElegir;
  final Set<int>? elegibles;

  /// Color fuerte de la etapa (la de Cosecha usa el fondo, que es el verde oscuro).
  /// Las actividades sin etapa propia (Poda, Embolsado…) usan el verde del sistema:
  /// su gris se confundiría con las plantas que no son de la tarea.
  Color get _acento {
    final e = tarea.etapa;
    if (e == Etapa.otra) return AppColors.primary;
    return e.color == Colors.white ? e.fondo : e.color;
  }

  _Estado _estado(PlantaMapa p) {
    final marcadas = {for (final m in tarea.plantas) m.id};
    if (!marcadas.contains(p.id)) return p.inactiva ? _Estado.inactiva : _Estado.noMarcada;
    if (tarea.plantaAnulada(p.id)) return _Estado.anulada;
    if (tarea.plantasRegistradas.contains(p.id)) return _Estado.registrada;
    if (tarea.deCompanero(p.id) != null) return _Estado.companero;
    return _Estado.pendiente;
  }

  @override
  Widget build(BuildContext context) {
    final filas = plantas.map((p) => p.fila!).toList();
    final columnas = plantas.map((p) => p.columna!).toList();
    final f0 = filas.reduce((a, b) => a < b ? a : b);
    final f1 = filas.reduce((a, b) => a > b ? a : b);
    final c0 = columnas.reduce((a, b) => a < b ? a : b);
    final c1 = columnas.reduce((a, b) => a > b ? a : b);
    final porPosicion = {for (final p in plantas) (p.fila!, p.columna!): p};
    final nColumnas = c1 - c0 + 1;

    final pendientes = tarea.plantas.where((m) {
      final p = plantas.where((x) => x.id == m.id).firstOrNull;
      return p != null && _estado(p) == _Estado.pendiente;
    }).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view_rounded, size: 18, color: AppColors.textoSecundario),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mapa · ${tarea.loteNombre}',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                pendientes == 0
                    ? 'Todas registradas'
                    : '$pendientes por registrar',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _acento),
              ),
            ],
          ),
          if (tarea.esGrupal) ...[
            const SizedBox(height: 4),
            Text(
              'Tarea en grupo con ${tarea.companeros.join(', ')} · '
              '${tarea.registradas} de ${tarea.totalPlantas} plantas (tú: ${tarea.registradasPropias})',
              style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
            ),
          ],
          if (onElegir != null) ...[
            const SizedBox(height: 4),
            Text(
              elegibles != null
                  ? 'Toca otra planta registrada (✓) para editar su registro.'
                  : 'Toca una planta resaltada para elegirla.',
              style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
            ),
          ],
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const espacio = 4.0;
              const anchoEtiqueta = 22.0;
              final lado = ((constraints.maxWidth - anchoEtiqueta - espacio * nColumnas) / nColumnas)
                  .clamp(14.0, 40.0);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Encabezado de columnas
                    Row(
                      children: [
                        const SizedBox(width: anchoEtiqueta),
                        for (var c = c0; c <= c1; c++)
                          Container(
                            width: lado,
                            margin: const EdgeInsets.only(right: espacio),
                            alignment: Alignment.center,
                            child: Text(
                              'C$c',
                              style: const TextStyle(fontSize: 9.5, color: AppColors.textoSecundario),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    for (var f = f0; f <= f1; f++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: espacio),
                        child: Row(
                          children: [
                            SizedBox(
                              width: anchoEtiqueta,
                              child: Text(
                                'F$f',
                                style: const TextStyle(fontSize: 9.5, color: AppColors.textoSecundario),
                              ),
                            ),
                            for (var c = c0; c <= c1; c++)
                              Padding(
                                padding: const EdgeInsets.only(right: espacio),
                                child: _celda(porPosicion[(f, c)], lado),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              if (onElegir != null) _Leyenda(muestra: _muestraElegida(12), texto: 'Elegida'),
              _Leyenda(muestra: _muestra(_Estado.pendiente, 12), texto: 'Por registrar'),
              _Leyenda(
                muestra: _muestra(_Estado.registrada, 12),
                texto: tarea.esGrupal ? 'Registrada por ti' : 'Registrada',
              ),
              if (tarea.esGrupal)
                _Leyenda(muestra: _muestra(_Estado.companero, 12), texto: 'De un compañero'),
              if (tarea.anulados.isNotEmpty)
                _Leyenda(muestra: _muestra(_Estado.anulada, 12), texto: 'Anulada (repetir)'),
              _Leyenda(muestra: _muestra(_Estado.noMarcada, 12), texto: 'Otra planta'),
              _Leyenda(muestra: _muestra(_Estado.inactiva, 12), texto: 'Inactiva'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _celda(PlantaMapa? p, double lado) {
    if (p == null) return SizedBox(width: lado, height: lado); // hueco
    final estado = _estado(p);
    final companero = estado == _Estado.companero ? tarea.deCompanero(p.id) : null;
    final elegible = onElegir != null &&
        (elegibles != null
            ? elegibles!.contains(p.id)
            : estado == _Estado.pendiente || estado == _Estado.anulada);
    final elegida = p.id == seleccionada;

    // Con una planta elegida, las demás por registrar se atenúan para que resalte
    final atenuada = seleccionada != null &&
        !elegida &&
        (elegibles != null ? elegibles!.contains(p.id) : estado == _Estado.pendiente);

    return Tooltip(
      message: companero == null ? p.codigo : '${p.codigo} · la registró $companero',
      // La planta de un compañero no se elige: al tocarla dice quién la registró
      triggerMode: companero != null ? TooltipTriggerMode.tap : TooltipTriggerMode.longPress,
      showDuration: const Duration(seconds: 2),
      child: GestureDetector(
        onTap: elegible ? () => onElegir!(p.id) : null,
        child: AnimatedScale(
          scale: elegida ? 1.12 : 1,
          duration: const Duration(milliseconds: 150),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: atenuada ? 0.45 : 1,
                duration: const Duration(milliseconds: 150),
                child: _muestra(estado, lado),
              ),
              if (elegida) ...[
                // Pin en el centro de la planta elegida
                Icon(
                  Icons.location_on,
                  size: lado * 0.7,
                  color: estado == _Estado.anulada ? AppColors.error : Colors.white,
                ),
                // Anillo oscuro separado del cuadro (doble borde)
                Positioned(
                  left: -3,
                  top: -3,
                  right: -3,
                  bottom: -3,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.texto, width: 2.5),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Muestra de la planta elegida para la leyenda.
  Widget _muestraElegida(double lado) {
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _acento,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.texto, width: 2),
      ),
      child: Icon(Icons.location_on, size: lado * 0.8, color: Colors.white),
    );
  }

  /// Cuadro de una planta según su estado (también se usa en la leyenda).
  Widget _muestra(_Estado estado, double lado) {
    final icono = lado * 0.6;
    switch (estado) {
      case _Estado.pendiente:
        return _cuadro(lado, relleno: _acento);
      case _Estado.registrada:
        return _cuadro(
          lado,
          relleno: _acento.withValues(alpha: 0.18),
          borde: _acento,
          hijo: Icon(Icons.check, size: icono, color: _acento),
        );
      case _Estado.companero:
        return _cuadro(
          lado,
          relleno: AppColors.textoSecundario.withValues(alpha: 0.14),
          borde: AppColors.textoSecundario,
          hijo: Icon(Icons.person, size: icono, color: AppColors.textoSecundario),
        );
      case _Estado.anulada:
        return _cuadro(
          lado,
          relleno: AppColors.errorLight,
          borde: AppColors.error,
          grosor: 2,
          hijo: Icon(Icons.priority_high, size: icono, color: AppColors.error),
        );
      case _Estado.noMarcada:
        return _cuadro(lado, relleno: AppColors.borde.withValues(alpha: 0.7));
      case _Estado.inactiva:
        return _cuadro(
          lado,
          relleno: Colors.white,
          borde: AppColors.borde,
          hijo: Icon(Icons.close, size: icono, color: AppColors.borde),
        );
    }
  }

  Widget _cuadro(double lado, {required Color relleno, Color? borde, double grosor = 1, Widget? hijo}) {
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: relleno,
        borderRadius: BorderRadius.circular(6),
        border: borde == null ? null : Border.all(color: borde, width: grosor),
      ),
      child: hijo,
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.muestra, required this.texto});

  final Widget muestra;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        muestra,
        const SizedBox(width: 5),
        Text(texto, style: const TextStyle(fontSize: 11.5, color: AppColors.textoSecundario)),
      ],
    );
  }
}
