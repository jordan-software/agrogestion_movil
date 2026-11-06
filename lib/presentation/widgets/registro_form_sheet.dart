import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/campo_formulario.dart';
import '../../data/models/registro_request.dart';
import '../../data/models/tarea.dart';
import '../../data/services/registros_service.dart';
import 'campo_texto.dart';
import 'etapa_chip.dart';

/// Formulario (modal inferior) para registrar el resultado de una tarea.
/// Los campos vienen del ERP (tipos_tarea_campos) dentro de cada tarea.
/// Devuelve un [ResultadoRegistro] si se guardó, o `null` si se canceló.
class RegistroFormSheet extends StatefulWidget {
  const RegistroFormSheet({super.key, required this.tarea});

  final Tarea tarea;

  static Future<ResultadoRegistro?> mostrar(BuildContext context, Tarea tarea) {
    return showModalBottomSheet<ResultadoRegistro>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false, // solo se cierra con Guardar o Cancelar
      enableDrag: false,
      backgroundColor: AppColors.neutral,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RegistroFormSheet(tarea: tarea),
    );
  }

  @override
  State<RegistroFormSheet> createState() => _RegistroFormSheetState();
}

class _RegistroFormSheetState extends State<RegistroFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _registrosService = RegistrosService();
  final _numero = NumberFormat.decimalPattern('es');

  // Se genera UNA sola vez: si el estudiante reintenta, no se duplica.
  // (Una corrección de un registro anulado también lleva su propio uuid nuevo.)
  final String _uuid = const Uuid().v4();

  /// Un controller por cada campo de texto o número (clave = columna).
  final Map<String, TextEditingController> _controles = {};

  /// Valor elegido en cada campo de opciones.
  final Map<String, String?> _opciones = {};

  /// Valor de cada campo de fecha.
  final Map<String, DateTime?> _fechas = {};

  /// Observaciones del estudiante (columna descripcion).
  final _observaciones = TextEditingController();

  /// Cantidad usada AHORA de cada insumo (clave = insumo_id).
  final Map<int, TextEditingController> _insumos = {};

  int? _plantaId;
  bool _errorPlanta = false;
  bool _guardando = false;
  String? _error;

  Tarea get _tarea => widget.tarea;

  @override
  void initState() {
    super.initState();
    for (final campo in _tarea.formulario) {
      switch (campo.tipo) {
        case TipoCampo.opciones:
          _opciones[campo.campo] = null;
          break;
        case TipoCampo.fecha:
          _fechas[campo.campo] = null;
          break;
        default:
          _controles[campo.campo] = TextEditingController();
      }
    }
    for (final insumo in _tarea.insumos) {
      _insumos[insumo.insumoId] = TextEditingController();
    }

    if (_tarea.plantas.length == 1) {
      // Una sola planta: queda elegida
      _plantaId = _tarea.plantas.first.id;
    } else {
      // Si solo hay UNA planta anulada por corregir, se elige sola
      final anuladas = _tarea.anulados.where((a) => a.plantaId != null).toList();
      if (anuladas.length == 1) _plantaId = anuladas.first.plantaId;
    }
  }

  @override
  void dispose() {
    for (final c in _controles.values) {
      c.dispose();
    }
    for (final c in _insumos.values) {
      c.dispose();
    }
    _observaciones.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ ayudantes

  num? _leerNumero(String texto, {required bool entero}) {
    final t = texto.trim();
    if (t.isEmpty) return null;
    return entero ? int.tryParse(t) : double.tryParse(t.replaceAll(',', '.'));
  }

  double _redondear(double valor) => (valor * 100).round() / 100;

  bool get _hayCambios =>
      _controles.values.any((c) => c.text.trim().isNotEmpty) ||
      _opciones.values.any((v) => v != null) ||
      _fechas.values.any((v) => v != null) ||
      _insumos.values.any((c) => c.text.trim().isNotEmpty) ||
      _observaciones.text.trim().isNotEmpty ||
      (_tarea.plantas.length > 1 && _plantaId != null);

  /// { columna: valor } solo con lo que el estudiante llenó.
  Map<String, Object> _valores() {
    final valores = <String, Object>{};
    for (final campo in _tarea.formulario) {
      switch (campo.tipo) {
        case TipoCampo.entero:
        case TipoCampo.decimal:
          final n = _leerNumero(
            _controles[campo.campo]!.text,
            entero: campo.tipo == TipoCampo.entero,
          );
          if (n != null) valores[campo.campo] = n;
          break;
        case TipoCampo.texto:
          final texto = _controles[campo.campo]!.text.trim();
          if (texto.isNotEmpty) valores[campo.campo] = texto;
          break;
        case TipoCampo.opciones:
          final valor = _opciones[campo.campo];
          if (valor != null) valores[campo.campo] = valor; // se guarda el VALOR
          break;
        case TipoCampo.fecha:
          final fecha = _fechas[campo.campo];
          if (fecha != null) valores[campo.campo] = DateFormat('yyyy-MM-dd').format(fecha);
          break;
      }
    }
    final observaciones = _observaciones.text.trim();
    if (observaciones.isNotEmpty) valores['descripcion'] = observaciones;
    return valores;
  }

  /// Insumos con el ACUMULADO de la tarea: lo ya reportado + lo de ahora.
  List<InsumoUsado> _insumosUsados() {
    final lista = <InsumoUsado>[];
    for (final insumo in _tarea.insumos) {
      final ahora = _leerNumero(_insumos[insumo.insumoId]!.text, entero: false);
      if (ahora == null || ahora <= 0) continue;
      lista.add(InsumoUsado(
        insumoId: insumo.insumoId,
        cantidadUsada: _redondear((insumo.usado ?? 0) + ahora.toDouble()),
      ));
    }
    return lista;
  }

  // ------------------------------------------------------------ acciones

  Future<void> _cancelar() async {
    if (!_hayCambios) {
      Navigator.of(context).pop();
      return;
    }
    final descartar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar registro?'),
        content: const Text('Los datos que ingresaste no se guardarán.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Seguir editando'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (descartar == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _errorPlanta = _tarea.requiereSeleccionPlanta && _plantaId == null;
    });

    final valido = _formKey.currentState!.validate();
    if (!valido || _errorPlanta) return;

    final registro = RegistroRequest(
      uuid: _uuid,
      tareaId: _tarea.id,
      plantaId: _tarea.requiereSeleccionPlanta ? _plantaId : null, // sin planta = todo el lote
      fechaRealizacion: DateTime.now(), // hora real, no editable
      valores: _valores(),
      insumos: _insumosUsados(),
    );

    setState(() => _guardando = true);
    try {
      final resultado = await _registrosService.crear(registro);
      if (mounted) Navigator.of(context).pop(resultado);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  // ------------------------------------------------------------ validaciones

  String? _validarNumero(CampoFormulario campo, String? texto) {
    final vacio = texto == null || texto.trim().isEmpty;
    if (vacio) return campo.obligatorio ? 'Campo obligatorio' : null;
    final n = _leerNumero(texto, entero: campo.tipo == TipoCampo.entero);
    if (n == null) return 'Número no válido';
    if (n < 0) return 'No puede ser negativo';
    return null;
  }

  // ------------------------------------------------------------ interfaz

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height;
    final teclado = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: teclado),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: alto * 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _encabezado(),
            const Divider(height: 1, color: AppColors.borde),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const TituloSeccion('Ubicación'),
                      _ubicacion(),
                      const SizedBox(height: 12),
                      _fechaAutomatica(),
                      if (_tarea.vencida) ...[
                        const SizedBox(height: 12),
                        _avisoVencida(),
                      ],
                      const TituloSeccion('Datos de la actividad'),
                      for (final campo in _tarea.formulario) ...[
                        _construirCampo(campo),
                        const SizedBox(height: 14),
                      ],
                      _campoObservaciones(),
                      if (_tarea.insumos.isNotEmpty) ...[
                        const TituloSeccion('Insumos usados'),
                        for (final insumo in _tarea.insumos) ...[
                          _campoInsumo(insumo),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
            _barraBotones(),
          ],
        ),
      ),
    );
  }

  Widget _encabezado() {
    final observacion = _tarea.observacion?.trim() ?? '';
    final mostrarObservacion = observacion.isNotEmpty && observacion != _tarea.titulo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
              EtapaChip(etapa: _tarea.etapa),
              const SizedBox(width: 8),
              Text(
                'Tarea #${_tarea.id}',
                style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _tarea.tieneAnulados ? 'Corregir registro' : 'Registrar actividad',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            _tarea.titulo,
            style: const TextStyle(fontSize: 13.5, color: AppColors.textoSecundario),
          ),
          if (mostrarObservacion) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sticky_note_2_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      observacion,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Registros anulados por el docente, con su motivo
          if (_tarea.tieneAnulados) ...[
            const SizedBox(height: 12),
            Container(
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
                          'Registro anulado por el docente',
                          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                  for (final a in _tarea.anulados)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${a.plantaCodigo != null ? 'Planta ${a.plantaCodigo}: ' : ''}'
                        '${a.motivo ?? 'Sin motivo indicado'}',
                        style: const TextStyle(fontSize: 13, color: AppColors.error),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Todo el lote, una planta fija, o selector de plantas.
  Widget _ubicacion() {
    if (!_tarea.requiereSeleccionPlanta) {
      return _cajaUbicacion(Icons.grid_view_rounded, 'Todo el lote · ${_tarea.loteNombre}');
    }
    if (_tarea.plantas.length == 1) {
      return _cajaUbicacion(
        Icons.park_outlined,
        'Planta ${_tarea.plantas.first.codigo} · ${_tarea.loteNombre}',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownMenu<int>(
            width: constraints.maxWidth,
            initialSelection: _plantaId,
            label: const Text('Planta *'),
            leadingIcon: const Icon(Icons.park_outlined, size: 20),
            menuHeight: 280,
            enableFilter: false,
            requestFocusOnTap: false,
            onSelected: (id) => setState(() {
              _plantaId = id;
              _errorPlanta = false;
            }),
            dropdownMenuEntries: _tarea.plantas.map((p) {
              final registrada = _tarea.plantasRegistradas.contains(p.id);
              final anulada = _tarea.plantaAnulada(p.id);
              return DropdownMenuEntry<int>(
                value: p.id,
                label: anulada
                    ? '${p.codigo} · corregir'
                    : (registrada ? '${p.codigo} · ya registrada' : p.codigo),
                enabled: anulada || !registrada,
              );
            }).toList(),
          ),
          if (_errorPlanta)
            const Padding(
              padding: EdgeInsets.only(left: 12, top: 6),
              child: Text(
                'Selecciona la planta',
                style: TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 6),
            child: Text(
              '${_tarea.registradas} de ${_tarea.totalPlantas} plantas registradas · ${_tarea.loteNombre}',
              style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cajaUbicacion(IconData icono, String texto) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icono, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  /// Fecha de hoy, solo informativa (no se puede cambiar).
  Widget _fechaAutomatica() {
    final hoy = DateFormat("EEEE d 'de' MMMM, yyyy", 'es').format(DateTime.now());
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borde),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available_outlined, size: 20, color: AppColors.textoSecundario),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fecha de realización',
                  style: TextStyle(fontSize: 12, color: AppColors.textoSecundario),
                ),
                const SizedBox(height: 2),
                Text(
                  hoy[0].toUpperCase() + hoy.substring(1),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Icon(Icons.lock_outline, size: 16, color: AppColors.textoSecundario),
        ],
      ),
    );
  }

  /// Vencida: se puede registrar, pero el ERP la marca "con atraso".
  Widget _avisoVencida() {
    final fin = DateFormat('d/MM/yyyy').format(_tarea.fechaFin);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tertiaryLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.schedule, color: AppColors.tertiary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Esta tarea venció el $fin. Puedes registrarla: quedará como realizada con atraso.',
              style: const TextStyle(color: AppColors.tertiary, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  /// Dibuja un campo según su tipo.
  Widget _construirCampo(CampoFormulario campo) {
    final etiqueta = campo.obligatorio ? '${campo.etiqueta} *' : campo.etiqueta;

    switch (campo.tipo) {
      case TipoCampo.entero:
      case TipoCampo.decimal:
        final esEntero = campo.tipo == TipoCampo.entero;
        return TextFormField(
          controller: _controles[campo.campo],
          keyboardType: esEntero
              ? TextInputType.number
              : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: esEntero
              ? [FilteringTextInputFormatter.digitsOnly]
              : [FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,2}'))],
          decoration: decoracionCampo(
            etiqueta: etiqueta,
            icono: _iconoDe(campo.unidad),
            sufijo: campo.unidad,
          ),
          validator: (v) => _validarNumero(campo, v),
        );

      case TipoCampo.texto:
        return TextFormField(
          controller: _controles[campo.campo],
          maxLength: 255,
          textCapitalization: TextCapitalization.sentences,
          decoration: decoracionCampo(etiqueta: etiqueta, icono: Icons.edit_outlined),
          validator: (v) =>
              campo.obligatorio && (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
        );

      case TipoCampo.fecha:
        return FormField<DateTime>(
          validator: (_) =>
              campo.obligatorio && _fechas[campo.campo] == null ? 'Elige una fecha' : null,
          builder: (estado) {
            final fecha = _fechas[campo.campo];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final elegida = await showDatePicker(
                  context: context,
                  initialDate: fecha ?? DateTime.now(),
                  firstDate: DateTime(DateTime.now().year - 1),
                  lastDate: DateTime.now(),
                );
                if (elegida != null) {
                  setState(() => _fechas[campo.campo] = elegida);
                  estado.didChange(elegida);
                }
              },
              child: InputDecorator(
                decoration: decoracionCampo(
                  etiqueta: etiqueta,
                  icono: Icons.calendar_today_outlined,
                ).copyWith(errorText: estado.errorText),
                child: Text(
                  fecha == null ? 'Toca para elegir' : DateFormat('d/MM/yyyy').format(fecha),
                ),
              ),
            );
          },
        );

      case TipoCampo.opciones:
        return FormField<String>(
          validator: (v) => campo.obligatorio && v == null ? 'Selecciona una opción' : null,
          builder: (estado) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textoSecundario,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: campo.opciones.map((op) {
                  final seleccionada = estado.value == op.valor;
                  return ChoiceChip(
                    label: Text(op.etiqueta),
                    selected: seleccionada,
                    onSelected: (s) {
                      final nuevo = s ? op.valor : null;
                      estado.didChange(nuevo);
                      setState(() => _opciones[campo.campo] = nuevo);
                    },
                    selectedColor: AppColors.secondaryLight,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: seleccionada ? AppColors.secondary : AppColors.borde),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: seleccionada ? AppColors.secondaryDark : AppColors.texto,
                    ),
                    checkmarkColor: AppColors.secondaryDark,
                  );
                }).toList(),
              ),
              if (estado.hasError)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    estado.errorText!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                ),
            ],
          ),
        );
    }
  }

  Widget _campoObservaciones() {
    return TextFormField(
      controller: _observaciones,
      minLines: 3,
      maxLines: 5,
      maxLength: 2000,
      textCapitalization: TextCapitalization.sentences,
      decoration: decoracionCampo(etiqueta: 'Observaciones', icono: Icons.notes_outlined),
    );
  }

  /// Insumo: el estudiante escribe lo que usó AHORA; se envía el total de la tarea.
  Widget _campoInsumo(InsumoTarea insumo) {
    final planificado = insumo.planificado == null
        ? null
        : 'Planificado: ${_numero.format(insumo.planificado)} ${insumo.unidad}';
    final reportado = (insumo.usado ?? 0) > 0
        ? 'Ya reportado: ${_numero.format(insumo.usado)} ${insumo.unidad}'
        : null;
    final detalle = [planificado, reportado].whereType<String>().join(' · ');

    return Container(
      padding: const EdgeInsets.all(14),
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
              const Icon(Icons.inventory_2_outlined, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  insumo.nombre,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (detalle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              detalle,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textoSecundario),
            ),
          ],
          const SizedBox(height: 10),
          TextFormField(
            controller: _insumos[insumo.insumoId],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d{0,2}'))],
            decoration: decoracionCampo(
              etiqueta: 'Cantidad usada ahora',
              icono: Icons.scale_outlined,
              sufijo: insumo.unidad,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final n = _leerNumero(v, entero: false);
              if (n == null) return 'Número no válido';
              if (n < 0) return 'No puede ser negativo';
              return null;
            },
          ),
        ],
      ),
    );
  }

  IconData _iconoDe(String? unidad) {
    switch (unidad) {
      case 'kg':
        return Icons.scale_outlined;
      case 'cm':
        return Icons.straighten;
      case 'L':
        return Icons.water_drop_outlined;
      case 'min':
        return Icons.timer_outlined;
      case 'ha':
      case 'm²':
        return Icons.landscape_outlined;
      default:
        return Icons.numbers;
    }
  }

  /// Botones fijos abajo: Cancelar y Guardar.
  Widget _barraBotones() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.borde)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null) ...[
              _AvisoError(texto: _error!),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: _guardando ? null : _cancelar,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.texto,
                        side: const BorderSide(color: AppColors.textoSecundario),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _guardando ? null : _guardar,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      child: _guardando
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                            )
                          : const Text('Guardar'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Título pequeño de cada sección del formulario.
class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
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

/// Caja roja de error.
class _AvisoError extends StatelessWidget {
  const _AvisoError({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: const TextStyle(color: AppColors.error, fontSize: 13.5)),
          ),
        ],
      ),
    );
  }
}
