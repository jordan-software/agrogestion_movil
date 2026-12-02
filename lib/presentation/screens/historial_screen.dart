import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/registro_historial.dart';
import '../../data/models/tarea.dart';
import '../../data/services/historial_service.dart';
import '../../data/services/sincronizacion_service.dart';
import '../../data/services/tareas_service.dart';
import '../widgets/estado_sincronizacion.dart';
import '../widgets/etapa_chip.dart';
import '../widgets/registro_detalle_sheet.dart';
import '../widgets/registro_form_sheet.dart';

enum FiltroHistorial { todos, enviados, sinEnviar }

/// HU03 – Historial de tareas realizadas, por semana o por rango de fechas.
class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key, this.visible = true});

  /// La pestaña está a la vista (al entrar, se actualiza).
  final bool visible;

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  final _servicio = HistorialService();
  final _sync = SincronizacionService.instancia;
  StreamSubscription<int>? _escuchaSync;
  StreamSubscription<List<RegistroPendienteFila>>? _escuchaLocal;

  // Rango mostrado: por defecto, la semana actual (lunes a domingo)
  late DateTime _desde = _lunes(DateTime.now());
  late DateTime _hasta = _sumarDias(_desde, 6);
  bool _rangoPersonalizado = false;

  List<RegistroHistorial>? _registros;
  Object? _error;
  DateTime? _datosDesde;
  bool _sinDatosDelServidor = false;
  bool _cargando = true;
  bool _actualizando = false;
  bool _enCurso = false;
  int _pedido = 0; // evita que una respuesta vieja pise a la nueva
  FiltroHistorial _filtro = FiltroHistorial.todos;

  static DateTime _soloDia(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime _sumarDias(DateTime d, int dias) => DateTime(d.year, d.month, d.day + dias);
  static DateTime _lunes(DateTime d) => _sumarDias(_soloDia(d), -(d.weekday - 1));

  @override
  void initState() {
    super.initState();
    _escuchaSync = _sync.alSubir.listen((_) => _cargar(silencioso: true));
    _escuchaLocal = AppDatabase.instancia.registrosPendientesDao
        .vigilar()
        .skip(1)
        .listen((_) => _cargar(silencioso: true));
    _cargar();
  }

  @override
  void didUpdateWidget(covariant HistorialScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) _cargar(silencioso: true);
  }

  @override
  void dispose() {
    _escuchaSync?.cancel();
    _escuchaLocal?.cancel();
    super.dispose();
  }

  // ----------------------------------------------------------- carga

  Future<void> _cargar({bool silencioso = false}) async {
    if (silencioso && _enCurso) return;
    final pedido = ++_pedido;
    _enCurso = true;
    setState(() {
      if (silencioso && _registros != null) {
        _actualizando = true;
      } else {
        _cargando = true;
      }
    });

    try {
      final r = await _servicio.obtener(desde: _desde, hasta: _hasta);
      if (!mounted || pedido != _pedido) return;
      setState(() {
        _registros = r.registros;
        _datosDesde = r.datosDesde;
        _sinDatosDelServidor = r.sinDatosDelServidor;
        _error = null;
      });
    } catch (e) {
      if (!mounted || pedido != _pedido) return;
      if (_registros == null) {
        setState(() => _error = e);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (pedido == _pedido) {
        _enCurso = false;
        if (mounted) {
          setState(() {
            _cargando = false;
            _actualizando = false;
          });
        }
      }
    }
  }

  /// Cambia el rango y recarga (vacía la lista para no mezclar semanas).
  void _cambiarRango(DateTime desde, DateTime hasta, {required bool personalizado}) {
    setState(() {
      _desde = _soloDia(desde);
      _hasta = _soloDia(hasta);
      _rangoPersonalizado = personalizado;
      _registros = null;
      _error = null;
    });
    _cargar();
  }

  void _moverSemana(int semanas) {
    final lunes = _sumarDias(_lunes(_desde), 7 * semanas);
    _cambiarRango(lunes, _sumarDias(lunes, 6), personalizado: false);
  }

  void _volverASemanaActual() {
    final lunes = _lunes(DateTime.now());
    _cambiarRango(lunes, _sumarDias(lunes, 6), personalizado: false);
  }

  Future<void> _elegirFechas() async {
    final hoy = _soloDia(DateTime.now());
    final finInicial = _hasta.isAfter(hoy) ? hoy : _hasta;
    final inicioInicial = _desde.isAfter(finInicial) ? finInicial : _desde;

    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoy.year - 1, 1, 1),
      lastDate: hoy,
      initialDateRange: DateTimeRange(start: inicioInicial, end: finInicial),
      helpText: 'Elige el rango de fechas',
      saveText: 'Ver',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.primary,
                onPrimary: Colors.white,
                secondaryContainer: AppColors.secondary.withValues(alpha: 0.35),
              ),
        ),
        child: child!,
      ),
    );
    if (rango == null) return;
    _cambiarRango(rango.start, rango.end, personalizado: true);
  }

  // ----------------------------------------------------------- textos del rango

  bool get _esSemanaActual => !_rangoPersonalizado && _desde == _lunes(DateTime.now());

  bool get _puedeAvanzar => _rangoPersonalizado || _desde.isBefore(_lunes(DateTime.now()));

  String _tituloRango() {
    if (_rangoPersonalizado) return 'Fechas seleccionadas';
    final actual = _lunes(DateTime.now());
    if (_desde == actual) return 'Esta semana';
    if (_desde == _sumarDias(actual, -7)) return 'Semana pasada';
    return 'Semana del ${DateFormat("d 'de' MMMM", 'es').format(_desde)}';
  }

  String _detalleRango() {
    final mismoMes = _desde.month == _hasta.month && _desde.year == _hasta.year;
    final ini = mismoMes
        ? DateFormat('EEE d', 'es').format(_desde)
        : DateFormat('EEE d MMM', 'es').format(_desde);
    final fin = DateFormat('EEE d MMM yyyy', 'es').format(_hasta);
    return '$ini – $fin';
  }

  // ----------------------------------------------------------- filtros y grupos

  bool _cumple(RegistroHistorial r, FiltroHistorial f) {
    switch (f) {
      case FiltroHistorial.todos:
        return true;
      case FiltroHistorial.enviados:
        return !r.local;
      case FiltroHistorial.sinEnviar:
        return r.local;
    }
  }

  /// "Hoy", "Ayer", "Jueves 15 de octubre"
  String _etiquetaDia(DateTime d) {
    final hoy = _soloDia(DateTime.now());
    final diferencia = hoy.difference(_soloDia(d)).inDays;
    if (diferencia == 0) return 'Hoy';
    if (diferencia == 1) return 'Ayer';
    final patron = d.year == hoy.year ? "EEEE d 'de' MMMM" : "EEEE d 'de' MMMM, yyyy";
    final t = DateFormat(patron, 'es').format(d);
    return t[0].toUpperCase() + t.substring(1);
  }

  Map<String, List<RegistroHistorial>> _agrupar(List<RegistroHistorial> lista) {
    final grupos = <String, List<RegistroHistorial>>{};
    for (final r in lista) {
      grupos.putIfAbsent(_etiquetaDia(r.fechaRealizacion), () => []).add(r);
    }
    return grupos;
  }

  // ----------------------------------------------------------- interfaz

  @override
  Widget build(BuildContext context) {
    final todos = _registros ?? const <RegistroHistorial>[];
    return Scaffold(
      body: Column(
        children: [
          _Encabezado(
            total: todos.length,
            sinEnviar: todos.where((r) => r.local).length,
          ),
          SizedBox(
            height: 3,
            child: _actualizando
                ? const LinearProgressIndicator(
                    color: AppColors.secondary,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
          EstadoSincronizacion(datosDesde: _datosDesde),
          _SelectorRango(
            titulo: _tituloRango(),
            detalle: _detalleRango(),
            personalizado: _rangoPersonalizado,
            puedeAvanzar: _puedeAvanzar,
            onAnterior: () => _moverSemana(-1),
            onSiguiente: () => _moverSemana(1),
            onCalendario: _elegirFechas,
            onVolver: _esSemanaActual ? null : _volverASemanaActual,
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                await _sync.sincronizar();
                await _cargar(silencioso: true);
              },
              child: _contenido(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_cargando && _registros == null) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (_error != null && _registros == null) return _vistaError(_error);

    final todos = _registros ?? const <RegistroHistorial>[];
    final conteo = {
      for (final f in FiltroHistorial.values) f: todos.where((r) => _cumple(r, f)).length,
    };
    final visibles = todos.where((r) => _cumple(r, _filtro)).toList();
    final grupos = _agrupar(visibles);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _BarraFiltros(
          seleccionado: _filtro,
          conteo: conteo,
          onCambiar: (f) => setState(() => _filtro = f),
        ),
        const SizedBox(height: 6),
        if (visibles.isEmpty)
          _vistaVacia()
        else
          for (final grupo in grupos.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8, left: 2),
              child: Text(
                grupo.key,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textoSecundario,
                ),
              ),
            ),
            for (final r in grupo.value) ...[
              _RegistroItem(
                registro: r,
                onTap: () => _verDetalle(r),
              ),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }

  /// Detalle del registro; si toca «Editar», abre el formulario con sus datos.
  Future<void> _verDetalle(RegistroHistorial r) async {
    final editar = await RegistroDetalleSheet.mostrar(context, r);
    if (editar != true || !mounted) return;

    // El formulario necesita la tarea (campos, plantas, fotos): se busca en mis-tareas
    final Tarea? tarea;
    try {
      final tareas = await TareasService().listarAsignadas();
      tarea = tareas.where((t) => t.id == r.tareaId).firstOrNull;
    } on ApiException catch (e) {
      _avisar(e.mensaje);
      return;
    }
    if (!mounted) return;
    if (tarea == null) {
      _avisar('No se encontró la tarea de este registro. Desliza para recargar e intenta de nuevo.');
      return;
    }

    final resultado = await RegistroFormSheet.mostrar(context, tarea, edicion: r);
    if (resultado == null || !mounted) return; // canceló
    _avisar(
      r.local
          ? 'Registro corregido. Se enviará automáticamente.'
          : resultado.guardadoLocal
              ? 'Sin conexión: los cambios quedaron en el celular y se enviarán automáticamente.'
              : 'Registro actualizado.',
      color: AppColors.primary,
    );
    _cargar(silencioso: true);
  }

  void _avisar(String texto, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(texto),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
      ));
  }

  Widget _vistaVacia() {
    String titulo;
    String detalle;
    IconData icono = Icons.history_rounded;

    if (_sinDatosDelServidor && _filtro != FiltroHistorial.sinEnviar) {
      titulo = 'Sin conexión';
      detalle = 'No hay una copia guardada de estas fechas. Conéctate a internet para consultarlas.';
      icono = Icons.cloud_off_rounded;
    } else {
      switch (_filtro) {
        case FiltroHistorial.todos:
          titulo = _esSemanaActual
              ? 'Aún no registras actividades esta semana'
              : 'No hay actividades en estas fechas';
          detalle = 'Usa las flechas o el calendario para consultar otras fechas.';
          break;
        case FiltroHistorial.enviados:
          titulo = 'Nada enviado en estas fechas';
          detalle = 'Los registros que lleguen a la nube aparecerán aquí.';
          break;
        case FiltroHistorial.sinEnviar:
          titulo = 'Todo está enviado';
          detalle = 'No hay registros pendientes en el celular para estas fechas.';
          icono = Icons.cloud_done_outlined;
          break;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        children: [
          Icon(icono, size: 56, color: AppColors.secondary),
          const SizedBox(height: 14),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            detalle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoSecundario),
          ),
        ],
      ),
    );
  }

  Widget _vistaError(Object? error) {
    final sesion = error is ApiException && error.noAutorizado;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 40),
        Icon(
          sesion ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
          size: 60,
          color: AppColors.tertiary,
        ),
        const SizedBox(height: 16),
        Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 20),
        Center(
          child: FilledButton(
            onPressed: () => _cargar(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Reintentar'),
          ),
        ),
      ],
    );
  }
}

/// Barra para moverse entre semanas o elegir un rango de fechas.
class _SelectorRango extends StatelessWidget {
  const _SelectorRango({
    required this.titulo,
    required this.detalle,
    required this.personalizado,
    required this.puedeAvanzar,
    required this.onAnterior,
    required this.onSiguiente,
    required this.onCalendario,
    this.onVolver,
  });

  final String titulo;
  final String detalle;
  final bool personalizado;
  final bool puedeAvanzar;
  final VoidCallback onAnterior;
  final VoidCallback onSiguiente;
  final VoidCallback onCalendario;
  final VoidCallback? onVolver; // null = ya está en la semana actual

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: personalizado ? null : onAnterior,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textoSecundario),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Semana siguiente',
                onPressed: personalizado || !puedeAvanzar ? null : onSiguiente,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              IconButton(
                tooltip: 'Elegir fechas',
                onPressed: onCalendario,
                icon: const Icon(Icons.date_range_rounded, color: AppColors.primary),
              ),
            ],
          ),
          if (onVolver != null)
            TextButton.icon(
              onPressed: onVolver,
              icon: const Icon(Icons.today_rounded, size: 18),
              label: const Text('Volver a esta semana'),
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
            ),
        ],
      ),
    );
  }
}

/// Fila del historial (al tocarla se abre el detalle).
class _RegistroItem extends StatelessWidget {
  const _RegistroItem({required this.registro, required this.onTap});

  final RegistroHistorial registro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = registro;
    final resumen = r.datos
        .where((d) => !d.esLargo)
        .take(2)
        .map((d) => '${d.etiqueta}: ${d.valorConUnidad}')
        .join('  ·  ');
    final ubicacion = [
      if (r.loteCodigo.isNotEmpty) 'Lote ${r.loteCodigo}',
      r.plantaCodigo != null ? 'Planta ${r.plantaCodigo}' : 'Todo el lote',
    ].join(' · ');
    final hora = DateFormat('HH:mm').format(r.fechaRegistro);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: r.local ? AppColors.tertiary.withValues(alpha: 0.55) : AppColors.borde,
              width: r.local ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                ubicacion,
                style: const TextStyle(fontSize: 13, color: AppColors.textoSecundario),
              ),
              if (resumen.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  resumen,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (r.fueraDePlazo) ...[
                    const Icon(Icons.schedule, size: 15, color: AppColors.tertiary),
                    const SizedBox(width: 5),
                    const Text(
                      'Fuera de plazo',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.tertiary,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    r.local ? 'Guardado $hora' : 'Enviado $hora',
                    style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.textoSecundario),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarraFiltros extends StatelessWidget {
  const _BarraFiltros({
    required this.seleccionado,
    required this.conteo,
    required this.onCambiar,
  });

  final FiltroHistorial seleccionado;
  final Map<FiltroHistorial, int> conteo;
  final ValueChanged<FiltroHistorial> onCambiar;

  static const _etiquetas = {
    FiltroHistorial.todos: 'Todos',
    FiltroHistorial.enviados: 'Enviados',
    FiltroHistorial.sinEnviar: 'Sin enviar',
  };

  Color _color(FiltroHistorial f) {
    switch (f) {
      case FiltroHistorial.todos:
        return AppColors.primary;
      case FiltroHistorial.enviados:
        return AppColors.secondaryDark;
      case FiltroHistorial.sinEnviar:
        return AppColors.tertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: FiltroHistorial.values.map((f) {
          final activo = f == seleccionado;
          final color = _color(f);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${_etiquetas[f]} (${conteo[f] ?? 0})'),
              selected: activo,
              showCheckmark: false,
              onSelected: (_) => onCambiar(f),
              selectedColor: color,
              backgroundColor: Colors.white,
              side: BorderSide(color: activo ? color : AppColors.borde),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: activo ? Colors.white : AppColors.texto,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Encabezado verde del historial.
class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.total, required this.sinEnviar});

  final int total;
  final int sinEnviar;

  @override
  Widget build(BuildContext context) {
    final base = '$total ${total == 1 ? 'registro' : 'registros'} en el período';
    final detalle = sinEnviar > 0 ? '$base · $sinEnviar sin enviar' : base;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.secondary,
                child: Icon(Icons.history_rounded, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Historial',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      detalle,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}