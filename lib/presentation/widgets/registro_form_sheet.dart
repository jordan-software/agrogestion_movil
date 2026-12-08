import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/network/conectividad.dart';
import '../../core/theme/app_colors.dart';
import '../../data/local/registros_pendientes_dao.dart';
import '../../data/models/campo_formulario.dart';
import '../../data/models/foto_evidencia.dart';
import '../../data/models/registro_historial.dart';
import '../../data/models/registro_request.dart';
import '../../data/models/tarea.dart';
import '../../data/services/evidencias_service.dart';
import '../../data/services/registros_service.dart';
import '../../data/services/sincronizacion_service.dart';
import 'campo_texto.dart';
import 'etapa_chip.dart';
import 'evidencia_tarea.dart';
import 'mapa_lote.dart';

/// Formulario (modal inferior) para registrar el resultado de una tarea.
/// Los campos vienen del ERP (tipos_tarea_campos) dentro de cada tarea.
/// Devuelve un [ResultadoRegistro] si se guardó, o `null` si se canceló.
class RegistroFormSheet extends StatefulWidget {
  const RegistroFormSheet({super.key, required this.tarea, this.edicion});

  final Tarea tarea;

  /// Registro ya enviado que se va a editar (null = registro nuevo).
  final RegistroHistorial? edicion;

  static Future<ResultadoRegistro?> mostrar(
    BuildContext context,
    Tarea tarea, {
    RegistroHistorial? edicion,
  }) {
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
      builder: (_) => RegistroFormSheet(tarea: tarea, edicion: edicion),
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

  // ---- fotos de evidencia (v13): son de la TAREA, se toman aquí mismo
  final _evidencias = EvidenciasService();

  /// Fotos tomadas en este formulario (si cancela, se borran).
  final Set<String> _fotosSesion = {};

  /// Fotos ya subidas que siguen en pantalla (al editar se pueden borrar).
  /// - Tarea con plantas: las fotos de ESTA planta (al editar, las de su registro).
  /// - Tarea de todo el lote: las de la tarea.
  /// (El estudiante solo agrega fotos: ocultarlas o borrarlas lo hace el docente.)
  List<FotoEvidencia> get _subidas => _tarea.fotos
      .where((f) => !f.oculta)
      .where((f) => !_porPlanta || (_editando && f.registroId == _edicion!.id))
      .toList();


  /// Al editar: cómo estaba el formulario al abrirlo (para saber si hubo cambios).
  String? _inicial;

  /// Fotos de esta tarea que siguen en el celular (borradores de este formulario + en cola).
  int _fotosEnCola = 0;
  StreamSubscription<List<FotoPendienteFila>>? _escuchaFotos;

  int? _plantaId;
  bool _errorPlanta = false;

  /// ¿Se pudo dibujar el mapa del lote? null = cargando · false = se usa la lista de plantas.
  bool? _hayMapa;
  bool _guardando = false;
  String? _error;

  /// La tarea del formulario (se actualiza si un compañero registra una planta mientras está abierto).
  late Tarea _tareaActual = widget.tarea;
  Tarea get _tarea => _tareaActual;
  /// Registro que se está editando (cambia si se toca otra planta en el mapa).
  late RegistroHistorial? _edicionActual = widget.edicion;
  RegistroHistorial? get _edicion => _edicionActual;

  /// Registros de esta tarea que siguen en el celular (para editar otra planta desde el mapa).
  List<RegistroPendienteFila> _localesTarea = const [];
  bool get _editando => _edicion != null;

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
    if (_editando) {
      _prellenar(_edicion!);
      // Registros de la tarea en el celular: también se pueden elegir en el mapa
      AppDatabase.instancia.registrosPendientesDao.listar().then((filas) {
        if (mounted) setState(() => _localesTarea = filas.where((f) => f.tareaId == _tarea.id).toList());
      });
    }

    _escuchaFotos = AppDatabase.instancia.fotosPendientesDao
        .vigilarDeTarea(_tarea.id)
        .listen((fotos) {
      if (!mounted) return;
      setState(() => _fotosEnCola = fotos.where((f) => f.estado != 'ERROR').length);
    });

    if (_tarea.plantas.length == 1) {
      // Una sola planta: queda elegida (salvo que ya la haya registrado un compañero)
      if (_tarea.deCompanero(_tarea.plantas.first.id) == null) _plantaId = _tarea.plantas.first.id;
    } else {
      // Si solo hay UNA planta anulada por corregir, se elige sola
      final anuladas = _tarea.anulados.where((a) => a.plantaId != null).toList();
      if (anuladas.length == 1) _plantaId = anuladas.first.plantaId;
    }
  }

  /// Edición: llena el formulario con lo que el estudiante ya había enviado.
  void _prellenar(RegistroHistorial r) {
    final porClave = {for (final d in r.datos) if (d.clave != null) d.clave!: d.crudo ?? d.valor};
    for (final campo in _tarea.formulario) {
      final crudo = porClave[campo.campo];
      if (crudo == null || crudo.isEmpty) continue;
      switch (campo.tipo) {
        case TipoCampo.opciones:
          if (campo.opciones.any((o) => o.valor == crudo)) _opciones[campo.campo] = crudo;
          break;
        case TipoCampo.fecha:
          _fechas[campo.campo] = DateTime.tryParse(crudo);
          break;
        case TipoCampo.decimal:
          final n = double.tryParse(crudo);
          _controles[campo.campo]!.text =
              n == null ? crudo : _numero.format(n).replaceAll('.', ''); // 12,5
          break;
        default:
          _controles[campo.campo]!.text = crudo;
      }
    }
    _observaciones.text = porClave['observaciones'] ?? '';
    _plantaId = r.plantaId;
    _inicial = _huella();
  }

  // ------------------------------------------------------------ editar otra planta desde el mapa

  /// Plantas cuyo registro todavía se puede corregir: en la nube sin validar ni anular,
  /// o guardado en el celular.
  Set<int> get _plantasEditables => {
        for (final e in _tarea.ultimosPorPlanta.entries)
          if (e.value['estado'] == 'REGISTRADO') e.key,
        for (final f in _localesTarea)
          if (f.plantaId != null) f.plantaId!,
      };

  Future<void> _cambiarPlantaEditada(int plantaId) async {
    if (plantaId == _plantaId) return;
    final codigo = _tarea.plantas.where((p) => p.id == plantaId).firstOrNull?.codigo ?? '';

    if (_hayCambios) {
      final cambiar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Cambiar de planta?'),
          content: Text(
            'Los cambios que hiciste en la planta ${_edicion?.plantaCodigo ?? ''} no se guardarán'
            '${_fotosSesion.isEmpty ? '' : ' y las fotos nuevas se borrarán'}.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir editando')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: Text('Editar $codigo'),
            ),
          ],
        ),
      );
      if (cambiar != true) return;
    }
    for (final uuid in _fotosSesion) {
      await _evidencias.quitar(uuid);
    }

    final nuevo = _registroDePlanta(plantaId, codigo);
    if (nuevo == null || !mounted) return;
    setState(() {
      _edicionActual = nuevo;
      _fotosSesion.clear();
      _error = null;
      for (final c in _controles.values) {
        c.clear();
      }
      _opciones.updateAll((_, _) => null);
      _fechas.updateAll((_, _) => null);
      _observaciones.clear();
      _prellenar(nuevo);
    });
  }

  /// Registro de una planta para editarlo: primero el del celular (aún sin enviar),
  /// si no, el último de la nube (viene en mis-tareas).
  RegistroHistorial? _registroDePlanta(int plantaId, String codigo) {
    final local = _localesTarea.where((f) => f.plantaId == plantaId).lastOrNull;
    final nube = _tarea.ultimosPorPlanta[plantaId];
    final Map<String, Object?> valores = local != null
        ? local.valoresMapa
        : {for (final e in (nube ?? const {}).entries) '${e.key}': e.value};
    if (local == null && nube == null) return null;

    final datos = <DatoRegistro>[
      for (final campo in _tarea.formulario)
        if (valores[campo.campo] != null)
          DatoRegistro(
            etiqueta: campo.etiqueta,
            valor: '${valores[campo.campo]}',
            clave: campo.campo,
            crudo: '${valores[campo.campo]}',
          ),
      if (valores['descripcion'] != null)
        DatoRegistro(
          etiqueta: 'Observaciones',
          valor: '${valores['descripcion']}',
          clave: 'observaciones',
          crudo: '${valores['descripcion']}',
        ),
    ];
    final fecha = local?.fechaRealizacion ??
        DateTime.tryParse('${nube?['fecha_1']}') ??
        DateTime.tryParse('${nube?['fecha_registro']}') ??
        DateTime.now();

    return RegistroHistorial(
      id: local == null ? (nube?['id'] as num?)?.toInt() : null,
      uuid: local?.uuid ?? nube?['uuid']?.toString(),
      estado: local == null
          ? EstadoEnvio.enviado
          : (local.conError ? EstadoEnvio.rechazado : EstadoEnvio.pendiente),
      fechaRealizacion: fecha,
      fechaRegistro: local?.creadoEn ?? DateTime.tryParse('${nube?['fecha_registro']}') ?? fecha,
      fueraDePlazo: false,
      tareaId: _tarea.id,
      tipoTarea: _tarea.tipoTarea,
      etapa: _tarea.etapa,
      estadoTarea: _tarea.estado,
      fechaFin: _tarea.fechaFin,
      loteCodigo: _tarea.loteNombre,
      loteNombre: '',
      plantaCodigo: codigo,
      plantaId: plantaId,
      datos: datos,
      fotos: _tarea.fotos,
      fotosMinimas: _tarea.fotosMinimas,
    );
  }

  /// Resumen del formulario para comparar si cambió algo.
  String _huella() => _valores().entries.map((e) => '${e.key}=${e.value}').join('|');

  @override
  void dispose() {
    for (final c in _controles.values) {
      c.dispose();
    }
    for (final c in _insumos.values) {
      c.dispose();
    }
    _observaciones.dispose();
    _escuchaFotos?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------ ayudantes

  num? _leerNumero(String texto, {required bool entero}) {
    final t = texto.trim();
    if (t.isEmpty) return null;
    return entero ? int.tryParse(t) : double.tryParse(t.replaceAll(',', '.'));
  }

  double _redondear(double valor) => (valor * 100).round() / 100;

  bool get _hayCambios => _editando
      ? _huella() != _inicial || _fotosSesion.isNotEmpty
      : _controles.values.any((c) => c.text.trim().isNotEmpty) ||
      _opciones.values.any((v) => v != null) ||
      _fechas.values.any((v) => v != null) ||
      _insumos.values.any((c) => c.text.trim().isNotEmpty) ||
      _observaciones.text.trim().isNotEmpty ||
      _fotosSesion.isNotEmpty ||
      (_tarea.plantas.length > 1 && _plantaId != null);

  /// Fotos que ya cuentan: subidas al ERP + las que esperan en el celular.
  int get _fotosTotales =>
      _tarea.fotos.where((f) => !f.oculta).length + _fotosEnCola;

  /// v14: si la tarea marca plantas, cada foto va con el registro de su planta (máximo 2).
  bool get _porPlanta => _tarea.requiereSeleccionPlanta;

  /// Registro al que se cuelgan las fotos: al editar se conserva el uuid original
  /// (el servidor corrige ese mismo registro).
  String get _uuidFotos => _edicion?.uuid ?? _uuid;

  /// Este registro deja la tarea completa (última planta, tarea de todo el lote, o una edición).
  bool get _completaLaTarea =>
      _editando ||
      !_tarea.requiereSeleccionPlanta ||
      _tarea.totalPlantas - _tarea.registradas <= 1;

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
    if (_editando) return lista; // al editar no se tocan los insumos ya reportados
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
        title: Text(_editando ? '¿Descartar los cambios?' : '¿Descartar registro?'),
        content: Text(
          _editando
              ? (_fotosSesion.isEmpty
                  ? 'El registro quedará como estaba antes de editarlo.'
                  : 'El registro quedará como estaba y las fotos nuevas se borrarán.')
              : (_fotosSesion.isEmpty
                  ? 'Los datos que ingresaste no se guardarán.'
                  : 'Los datos y las fotos que tomaste no se guardarán.'),
        ),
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
    if (descartar != true) return;
    for (final uuid in _fotosSesion) {
      await _evidencias.quitar(uuid);
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ------------------------------------------------------------ fotos de evidencia

  Future<void> _tomarFoto() async {
    try {
      // Borrador: no se sube hasta que se guarde el registro
      final uuid = await _evidencias.tomar(
        tareaId: _tarea.id,
        registroUuid: _porPlanta ? _uuidFotos : null,
        borrador: true,
      );
      if (uuid != null && mounted) setState(() => _fotosSesion.add(uuid));
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'camera_access_denied'
            ? 'Sin permiso para usar la cámara. Actívalo en los ajustes del celular.'
            : 'No se pudo abrir la cámara.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  Future<void> _quitarFoto(String uuid) async {
    final quitar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Quitar esta foto?'),
        content: const Text('Todavía no se envió. Se borrará del celular.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (quitar != true) return;
    await _evidencias.quitar(uuid);
    if (mounted) setState(() => _fotosSesion.remove(uuid));
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _errorPlanta = !_editando && _tarea.requiereSeleccionPlanta && _plantaId == null;
    });

    final valido = _formKey.currentState!.validate();
    if (!valido || _errorPlanta) {
      // Cuadro con lo que falta (además de marcar cada campo en rojo)
      final vacios = _faltantes();
      if (vacios.isNotEmpty && mounted) await _avisarFaltantes(vacios);
      return;
    }

    // v13: con este registro la tarea queda completa → debe tener sus fotos de evidencia
    final faltan = _tarea.fotosMinimas - _fotosTotales;
    if (_completaLaTarea && faltan > 0) {
      final texto = 'Toma ${faltan == 1 ? 'la foto' : '$faltan fotos'} de evidencia para '
          'completar la tarea (Fotos: $_fotosTotales de ${_tarea.fotosMinimas}).';
      setState(() => _error = texto);
      await _avisarFaltantes([texto]);
      return;
    }

    // Confirmación antes de guardar / actualizar
    if (!await _confirmarGuardado()) return;

    final editaLocal = _edicion?.local == true;
    final registro = RegistroRequest(
      // Si se corrige un registro que sigue en el celular, se conserva su uuid
      uuid: editaLocal ? _edicion!.uuid! : _uuid,
      tareaId: _tarea.id,
      plantaId: _tarea.requiereSeleccionPlanta ? _plantaId : null, // sin planta = todo el lote
      // hora real, no editable (al editar se conserva el día en que se hizo)
      fechaRealizacion: _edicion?.fechaRealizacion ?? DateTime.now(),
      valores: _valores(),
      insumos: _insumosUsados(),
    );

    setState(() => _guardando = true);
    try {
      final nuevas = _fotosSesion.length;
      final ResultadoRegistro resultado;
      if (editaLocal) {
        // Aún no se envía: se cambian sus datos en la cola (mismo uuid) y sube después
        await AppDatabase.instancia.registrosPendientesDao
            .actualizarValores(registro.uuid, registro.valores);
        await _evidencias.confirmar(_fotosSesion);
        _fotosSesion.clear();
        resultado = ResultadoRegistro(
          finalizada: false,
          fueraDePlazo: false,
          registro: registro,
          guardadoLocal: true,
        );
        unawaited(SincronizacionService.instancia.sincronizar());
      } else if (_porPlanta) {
        // Foto por planta: va con su registro, así que primero el registro y luego las fotos
        // (después de subirlas se finaliza la tarea si ya está completa).
        resultado = await _registrosService.crear(registro);
        await _evidencias.confirmar(_fotosSesion);
        _fotosSesion.clear();
        if (nuevas > 0 && !resultado.guardadoLocal) await SincronizacionService.instancia.sincronizar();
      } else {
        // Todo el lote: las fotos suben ANTES que el registro; así, al registrar, el ERP
        // ya las tiene y la tarea se finaliza al momento (sin señal, quedan en cola).
        await _evidencias.confirmar(_fotosSesion);
        _fotosSesion.clear(); // ya no son borradores: si algo falla, no se borran al cancelar
        if (_fotosEnCola > 0) await SincronizacionService.instancia.sincronizar();
        resultado = await _registrosService.crear(registro);
      }
      if (mounted) Navigator.of(context).pop(resultado.conFotosNuevas(nuevas));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.codigo == 'PLANTA_DE_COMPANERO' && registro.plantaId != null) {
        // Tarea en grupo: un compañero registró esa planta hace un momento.
        // Se marca en el mapa y hay que elegir otra (los datos escritos se conservan).
        setState(() {
          _tareaActual = _tarea.conPlantaDeCompanero(
            registro.plantaId!,
            e.datos?['estudiante']?.toString() ?? 'un compañero',
          );
          _plantaId = null;
          _error = e.mensaje;
        });
      } else {
        setState(() => _error = e.mensaje);
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// Datos obligatorios que faltan o están mal, en palabras para el estudiante.
  List<String> _faltantes() {
    final lista = <String>[
      if (_errorPlanta)
        _hayMapa != false
            ? 'Elige en el mapa la planta que trabajaste.'
            : 'Selecciona la planta que trabajaste.',
    ];
    for (final campo in _tarea.formulario) {
      final nombre = '«${campo.etiqueta}»';
      if (campo.tipo == TipoCampo.entero || campo.tipo == TipoCampo.decimal) {
        final error = _validarNumero(campo, _controles[campo.campo]!.text);
        if (error == 'Campo obligatorio') {
          lista.add('Ingresa un valor en $nombre.');
        } else if (error != null) {
          lista.add('$nombre: ${error.toLowerCase()}.');
        }
      } else if (campo.tipo == TipoCampo.texto) {
        if (_controles[campo.campo]!.text.trim().isEmpty) lista.add('Escribe $nombre.');
      } else if (campo.tipo == TipoCampo.opciones) {
        if (_opciones[campo.campo] == null) lista.add('Elige una opción en $nombre.');
      } else if (campo.tipo == TipoCampo.fecha) {
        if (_fechas[campo.campo] == null) lista.add('Elige la fecha de $nombre.');
      }
    }
    return lista;
  }

  /// Cuadro de alerta con la lista de lo que falta.
  Future<void> _avisarFaltantes(List<String> faltan) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.tertiary, size: 32),
        title: Text(faltan.length == 1 ? 'Falta un dato' : 'Faltan ${faltan.length} datos'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final f in faltan)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(f)),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  /// «¿Guardar registro?» / «¿Actualizar registro?» con un resumen de lo que se envía.
  Future<bool> _confirmarGuardado() async {
    final hayRed = await Conectividad.hayRed();
    if (!mounted) return false;
    final planta = _editando
        ? _edicion!.plantaCodigo
        : _tarea.plantas.where((p) => p.id == _plantaId).firstOrNull?.codigo;
    final fotos = _fotosSesion.length;
    final detalle = [
      planta == null ? 'Todo el lote · ${_tarea.loteNombre}' : 'Planta $planta',
      if (fotos > 0) fotos == 1 ? '1 foto nueva' : '$fotos fotos nuevas',
      if (_completaLaTarea && !_editando) 'Con este registro se completa la tarea',
    ].join('\n');
    final envio = hayRed && _edicion?.local != true
        ? 'Se enviará ahora a la nube.'
        : 'Sin conexión: quedará guardado en el celular y se enviará automáticamente.';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_editando ? '¿Actualizar registro?' : '¿Guardar registro?'),
        content: Text('${_tarea.tipoTarea}\n$detalle\n\n$envio'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Revisar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(_editando ? 'Actualizar' : 'Guardar'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  // ------------------------------------------------------------ validaciones

  String? _validarNumero(CampoFormulario campo, String? texto) {
    final vacio = texto == null || texto.trim().isEmpty;
    if (vacio) return 'Campo obligatorio';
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

    // Botón «atrás» del celular: mismo aviso que «Cancelar» (si hay datos, pregunta)
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_guardando) _cancelar();
      },
      child: Padding(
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
                        // Mapa del lote: a dónde ir y cuáles faltan (tocar una planta la elige)
                        if (_tarea.requiereSeleccionPlanta) ...[
                          const SizedBox(height: 12),
                          if (_editando)
                            // Al editar: tocar otra planta registrada abre su registro aquí mismo
                            MapaLote(
                              tarea: _tarea,
                              seleccionada: _plantaId,
                              elegibles: _plantasEditables,
                              onElegir: _plantasEditables.length > 1 ? _cambiarPlantaEditada : null,
                            )
                          else
                            MapaLote(
                              tarea: _tarea,
                              seleccionada: _plantaId,
                              onElegir: _tarea.plantas.length > 1
                                  ? (id) => setState(() {
                                        _plantaId = id;
                                        _errorPlanta = false;
                                      })
                                  : null,
                              onCargado: (hay) => setState(() => _hayMapa = hay),
                            ),
                        ],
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
                        if (_tarea.insumos.isNotEmpty && !_editando) ...[
                          const TituloSeccion('Insumos usados'),
                          for (final insumo in _tarea.insumos) ...[
                            _campoInsumo(insumo),
                            const SizedBox(height: 12),
                          ],
                        ],
                        // v13: fotos de evidencia de la tarea (el recuadro trae su título y «Fotos: N de M»)
                        const SizedBox(height: 20),
                        EvidenciaTarea(
                          tarea: _tarea,
                          onTomarFoto: _tomarFoto,
                          onQuitarFoto: _quitarFoto,
                          subidas: _subidas,
                          registroUuid: _porPlanta ? _uuidFotos : null,
                          maximo: _porPlanta ? Tarea.maxFotosPorPlanta : Tarea.maxFotos,
                          fotosTarea: _fotosTotales,
                          completaTarea: _completaLaTarea,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _barraBotones(),
            ],
          ),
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
            _editando
                ? 'Editar registro'
                : (_tarea.tieneAnulados ? 'Corregir registro' : 'Registrar actividad'),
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
    if (_editando) {
      // Al editar no se cambia la planta: se corrigen los datos de ese registro
      final planta = _edicion!.plantaCodigo;
      return planta == null
          ? _cajaUbicacion(Icons.grid_view_rounded, 'Todo el lote · ${_tarea.loteNombre}')
          : _cajaUbicacion(Icons.park_outlined, 'Planta $planta · ${_tarea.loteNombre}');
    }
    if (!_tarea.requiereSeleccionPlanta) {
      return _cajaUbicacion(Icons.grid_view_rounded, 'Todo el lote · ${_tarea.loteNombre}');
    }
    if (_tarea.plantas.length == 1) {
      return _cajaUbicacion(
        Icons.park_outlined,
        'Planta ${_tarea.plantas.first.codigo} · ${_tarea.loteNombre}',
      );
    }

    final avance = Padding(
      padding: const EdgeInsets.only(left: 12, top: 6),
      child: Text(
        _tarea.esGrupal
            ? '${_tarea.registradas} de ${_tarea.totalPlantas} plantas registradas por el grupo '
                '(tú: ${_tarea.registradasPropias}) · ${_tarea.loteNombre}'
            : '${_tarea.registradas} de ${_tarea.totalPlantas} plantas registradas · ${_tarea.loteNombre}',
        style: const TextStyle(fontSize: 12, color: AppColors.textoSecundario),
      ),
    );

    // Con mapa: la planta se elige tocándola en el mapa; aquí solo se muestra cuál es
    if (_hayMapa != false) {
      final elegida = _tarea.plantas.where((p) => p.id == _plantaId).firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (elegida != null)
            _cajaUbicacion(Icons.park_outlined, 'Planta ${elegida.codigo} · ${_tarea.loteNombre}')
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _errorPlanta ? AppColors.error : AppColors.borde,
                  width: _errorPlanta ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.touch_app_outlined,
                    size: 20,
                    color: _errorPlanta ? AppColors.error : AppColors.textoSecundario,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Planta * · elígela tocándola en el mapa',
                      style: TextStyle(
                        color: _errorPlanta ? AppColors.error : AppColors.textoSecundario,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_errorPlanta)
            const Padding(
              padding: EdgeInsets.only(left: 12, top: 6),
              child: Text(
                'Toca en el mapa la planta que trabajaste',
                style: TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          avance,
        ],
      );
    }

    // Sin mapa (lote sin filas/columnas o sin datos guardados): lista de plantas
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownMenu<int>(
            key: ValueKey(_plantaId),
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
              final companero = _tarea.deCompanero(p.id);
              return DropdownMenuEntry<int>(
                value: p.id,
                label: anulada
                    ? '${p.codigo} · corregir'
                    : registrada
                        ? '${p.codigo} · ya registrada'
                        : companero != null
                            ? '${p.codigo} · la registró $companero'
                            : p.codigo,
                enabled: anulada || (!registrada && companero == null),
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
          avance,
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
    final hoy = DateFormat("EEEE d 'de' MMMM, yyyy", 'es')
        .format(_edicion?.fechaRealizacion ?? DateTime.now());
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
    // Todos los datos de la actividad son obligatorios (solo Observaciones es opcional)
    final etiqueta = '${campo.etiqueta} *';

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
              v == null || v.trim().isEmpty ? 'Campo obligatorio' : null,
        );

      case TipoCampo.fecha:
        return FormField<DateTime>(
          validator: (_) =>
              _fechas[campo.campo] == null ? 'Elige una fecha' : null,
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
          // Al editar arranca con lo guardado (y se reinicia si se cambia de planta en el mapa)
          key: ValueKey('${campo.campo}-${_edicion?.uuid ?? ''}'),
          initialValue: _opciones[campo.campo],
          validator: (_) => _opciones[campo.campo] == null ? 'Selecciona una opción' : null,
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
                  final seleccionada = _opciones[campo.campo] == op.valor;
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
