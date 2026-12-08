import 'campo_formulario.dart';
import 'foto_evidencia.dart';
import 'registro_request.dart';

/// Etapa / tipo de tarea (para el color e ícono del chip).
enum Etapa {
  floracion,
  fructificacion,
  madurez,
  cosecha,
  riego,
  fertilizacion,
  siembra,
  preparacionSuelo,
  otra,
}

/// Desde el valor que manda el historial (FLORACION, COSECHA...).
Etapa etapaDesdeApi(String? valor) {
  switch ((valor ?? '').toUpperCase()) {
    case 'FLORACION':
      return Etapa.floracion;
    case 'FRUCTIFICACION':
      return Etapa.fructificacion;
    case 'MADUREZ':
      return Etapa.madurez;
    case 'COSECHA':
      return Etapa.cosecha;
    case 'RIEGO':
      return Etapa.riego;
    case 'FERTILIZACION':
      return Etapa.fertilizacion;
    case 'SIEMBRA':
      return Etapa.siembra;
    case 'PREPARACION_SUELO':
      return Etapa.preparacionSuelo;
    default:
      return Etapa.otra;
  }
}

/// Desde el nombre del tipo de tarea del ERP ("Fertilizacion", "Preparacion del Suelo"...).
Etapa etapaDesdeTipo(String nombre) {
  final n = nombre
      .toUpperCase()
      .replaceAll('Á', 'A')
      .replaceAll('É', 'E')
      .replaceAll('Í', 'I')
      .replaceAll('Ó', 'O')
      .replaceAll('Ú', 'U');
  if (n.contains('FRUCTIFICACION')) return Etapa.fructificacion;
  if (n.contains('FLORACION')) return Etapa.floracion;
  if (n.contains('MADUREZ') || n.contains('MADURACION')) return Etapa.madurez;
  if (n.contains('COSECHA')) return Etapa.cosecha;
  if (n.contains('RIEGO')) return Etapa.riego;
  if (n.contains('FERTILIZ')) return Etapa.fertilizacion;
  if (n.contains('SIEMBRA')) return Etapa.siembra;
  if (n.contains('PREPARACION')) return Etapa.preparacionSuelo;
  return Etapa.otra;
}

enum Situacion { pendiente, realizada, vencida }

enum Prioridad { alta, media, baja }

Prioridad prioridadDesdeApi(String? valor) {
  switch ((valor ?? '').toUpperCase()) {
    case 'ALTA':
      return Prioridad.alta;
    case 'BAJA':
      return Prioridad.baja;
    default:
      return Prioridad.media;
  }
}

/// Planta en la que se trabaja la tarea (solo si el docente las eligió).
class PlantaTarea {
  const PlantaTarea({required this.id, required this.codigo});

  final int id;
  final String codigo; // ej. T001-L1-F02C03

  factory PlantaTarea.fromJson(Map<String, dynamic> json) => PlantaTarea(
        id: (json['id'] as num).toInt(),
        codigo: (json['codigo_planta'] ?? json['codigo'] ?? '').toString(),
      );
}

/// Insumo planificado para la tarea y lo que el estudiante ya reportó.
class InsumoTarea {
  const InsumoTarea({
    required this.insumoId,
    required this.nombre,
    required this.unidad,
    this.planificado,
    this.usado,
  });

  final int insumoId;
  final String nombre;
  final String unidad;
  final double? planificado; // para toda la actividad
  final double? usado; // acumulado ya reportado por este estudiante

  InsumoTarea conUsado(double total) => InsumoTarea(
        insumoId: insumoId,
        nombre: nombre,
        unidad: unidad,
        planificado: planificado,
        usado: total,
      );

  factory InsumoTarea.fromJson(Map<String, dynamic> json) => InsumoTarea(
        insumoId: (json['insumo_id'] as num).toInt(),
        nombre: (json['nombre'] ?? '').toString(),
        unidad: (json['unidad'] ?? '').toString(),
        planificado: (json['planificado'] as num?)?.toDouble(),
        usado: (json['usado'] as num?)?.toDouble(),
      );
}

/// Registro que el docente anuló y que el estudiante debe corregir.
class RegistroAnulado {
  const RegistroAnulado({this.plantaId, this.plantaCodigo, this.motivo});

  final int? plantaId; // null = registro de todo el lote
  final String? plantaCodigo;
  final String? motivo;
}

/// Tarea asignada al estudiante (GET /agronomia/mis-tareas del ERP).
class Tarea {
  const Tarea({
    required this.id,
    required this.estado,
    required this.tipoTarea,
    required this.tipoTareaId,
    required this.appRegistro,
    required this.titulo,
    required this.prioridad,
    required this.loteId,
    required this.loteNombre,
    required this.plantas,
    required this.campos,
    required this.plantasRegistradas,
    required this.registroLote,
    required this.insumos,
    required this.fechaInicio,
    required this.fechaFin,
    this.anulados = const [],
    this.horaInicio,
    this.horaFin,
    this.color,
    this.observacion,
    this.fueraDePlazo = false,
    this.pendientesSync = 0,
    this.fotosMinimas = 0,
    this.fotosVisibles = 0,
    this.fotos = const [],
    this.fotosLocales = 0,
    this.ultimoRegistroUuid,
    this.ultimosPorPlanta = const {},
    this.companeros = const [],
    this.plantasDeCompaneros = const {},
    this.companerosRegistradas = const {},
  });

  final int id;
  final String estado; // PENDIENTE | EN_PROCESO | FINALIZADA | CANCELADA
  final String tipoTarea;
  final int tipoTareaId;
  final String appRegistro; // PRODUCCION | SANIDAD
  final String titulo;
  final Prioridad prioridad;
  final int loteId;
  final String loteNombre;

  /// Vacía = la tarea es para todo el lote (un solo registro).
  final List<PlantaTarea> plantas;
  final List<CampoFormulario> campos;

  /// Plantas cuyo último registro está por revisar o validado (en la nube o en el celular).
  final Set<int> plantasRegistradas;

  /// El último registro de todo el lote no está anulado.
  final bool registroLote;

  /// Registros anulados por el docente que hay que corregir.
  final List<RegistroAnulado> anulados;

  final List<InsumoTarea> insumos;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final String? horaInicio;
  final String? horaFin;
  final String? color;
  final String? observacion;
  final bool fueraDePlazo;
  final int pendientesSync;

  // ------------------------------------------------------------ fotos de evidencia (v13)

  /// Fotos que exige el ERP para finalizar (0 = opcionales, máximo 5).
  final int fotosMinimas;

  /// Fotos ya subidas que cuentan (no ocultas ni de un registro anulado).
  final int fotosVisibles;

  /// Fotos ya subidas al ERP (incluye las ocultas, con su motivo).
  final List<FotoEvidencia> fotos;

  /// Fotos tomadas que siguen en el celular sin subir.
  final int fotosLocales;

  /// uuid del último registro vigente (no anulado): si la tarea marca plantas,
  /// la foto que se toma desde la tarjeta se cuelga de él (v14: foto por planta).
  final String? ultimoRegistroUuid;

  /// v14: si la tarea marca plantas, cada foto va con el registro de su planta (máximo 2).
  static const maxFotosPorPlanta = 2;

  /// Último registro en la nube de cada planta (JSON del ERP: id, uuid, estado y sus
  /// columnas). Sirve para editar otra planta desde el mapa sin volver al historial.
  final Map<int, Map<dynamic, dynamic>> ultimosPorPlanta;

  static const maxFotos = 5;

  // ------------------------------------------------------------ tarea en grupo

  /// Compañeros que tienen esta misma actividad (vacío = tarea individual).
  final List<String> companeros;

  /// Plantas que ya tomó un compañero (id → su nombre). No se pueden registrar ni editar aquí.
  final Map<int, String> plantasDeCompaneros;

  /// De esas, las que tienen su registro vigente (no anulado): cuentan para el avance del grupo.
  final Set<int> companerosRegistradas;

  bool get esGrupal => companeros.isNotEmpty;

  /// Nombre del compañero que registró la planta (null = libre o mía).
  String? deCompanero(int plantaId) =>
      plantasRegistradas.contains(plantaId) ? null : plantasDeCompaneros[plantaId];

  /// Plantas (o el lote) que registré yo.
  int get registradasPropias => requiereSeleccionPlanta
      ? plantas.where((p) => plantasRegistradas.contains(p.id)).length
      : (registroLote ? 1 : 0);

  /// En grupo solo se termina la tarea de quien registró al menos una planta.
  bool get participo => !esGrupal || registradasPropias > 0;

  /// El grupo ya registró todas las plantas, pero yo no registré ninguna.
  bool get grupoSinMi => esGrupal && plantasCompletas && registradasPropias == 0 && estado != 'FINALIZADA';

  int get fotosTotales => fotosVisibles + fotosLocales;

  int get fotosFaltantes => (fotosMinimas - fotosTotales).clamp(0, maxFotos);

  bool get pideFotos => fotosMinimas > 0;

  /// Se puede tomar otra foto: la tarea no está cerrada y no llegó al máximo.
  bool get puedeTomarFoto => estado != 'FINALIZADA' && fotosTotales < maxFotos;

  /// Fotos que el docente ocultó (se muestran con su motivo).
  List<FotoEvidencia> get fotosOcultas => fotos.where((f) => f.oculta).toList();

  /// Todas las plantas (o el lote) tienen su registro, aunque falten fotos.
  bool get plantasCompletas => registradas >= totalPlantas;

  /// Ya registró todo, pero le falta la foto de evidencia para terminar.
  bool get faltaSoloEvidencia =>
      !tieneAnulados && estado != 'FINALIZADA' && plantasCompletas && participo && fotosFaltantes > 0;

  // ------------------------------------------------------------ calculados

  Etapa get etapa => etapaDesdeTipo(tipoTarea);

  bool get requiereSeleccionPlanta => plantas.isNotEmpty;

  int get totalPlantas => requiereSeleccionPlanta ? plantas.length : 1;

  /// Plantas con registro: las mías y, en grupo, también las de mis compañeros.
  int get registradas => requiereSeleccionPlanta
      ? plantas
          .where((p) => plantasRegistradas.contains(p.id) || companerosRegistradas.contains(p.id))
          .length
      : (registroLote ? 1 : 0);

  /// Hay registros anulados por corregir (el ERP devolvió la tarea a EN_PROCESO).
  bool get tieneAnulados => anulados.isNotEmpty;

  bool get realizada =>
      !tieneAnulados &&
      (estado == 'FINALIZADA' || (plantasCompletas && fotosFaltantes == 0 && participo));

  bool get vencida {
    if (realizada) return false;
    final hoy = DateTime.now();
    return DateTime(hoy.year, hoy.month, hoy.day).isAfter(fechaFin);
  }

  Situacion get situacion =>
      realizada ? Situacion.realizada : (vencida ? Situacion.vencida : Situacion.pendiente);

  bool get enProgreso =>
      (requiereSeleccionPlanta && registradas > 0 && !realizada) || faltaSoloEvidencia;

  bool get registradaLocalmente => pendientesSync > 0;

  /// ¿Esta planta tiene un registro anulado por corregir?
  bool plantaAnulada(int plantaId) => anulados.any((a) => a.plantaId == plantaId);

  List<CampoFormulario> get formulario => campos.where((c) => !c.esFechaRealizacion).toList();

  String? get plantaCodigo => plantas.length == 1 ? plantas.first.codigo : null;
  int? get plantaId => plantas.length == 1 ? plantas.first.id : null;

  String get loteCodigo => loteNombre;

  bool get consumeInsumos => insumos.isNotEmpty;

  // ------------------------------------------------------------ copias

  /// Copia con un registro más (actualización inmediata en pantalla).
  Tarea conRegistro({
    required bool finalizada,
    required bool fueraDePlazo,
    bool local = false,
    int? plantaId,
    String? registroUuid,
    List<InsumoUsado> insumosUsados = const [],
  }) {
    final usados = {for (final i in insumosUsados) i.insumoId: i.cantidadUsada};
    return _copiar(
      estado: finalizada ? 'FINALIZADA' : (estado == 'PENDIENTE' ? 'EN_PROCESO' : estado),
      plantasRegistradas: {...plantasRegistradas, if (plantaId != null) plantaId},
      registroLote: registroLote || plantaId == null,
      // la planta (o el lote) corregida deja de estar anulada
      anulados: anulados.where((a) => a.plantaId != plantaId).toList(),
      insumos: insumos
          .map((i) => usados.containsKey(i.insumoId) ? i.conUsado(usados[i.insumoId]!) : i)
          .toList(),
      fueraDePlazo: this.fueraDePlazo || fueraDePlazo,
      pendientesSync: pendientesSync + (local ? 1 : 0),
      ultimoRegistroUuid: registroUuid ?? ultimoRegistroUuid,
    );
  }

  /// Copia con los datos del grupo (GET /movil/tareas/grupo de backend-produccion).
  Tarea conGrupo({
    required List<String> companeros,
    required Map<int, String> plantasDeCompaneros,
    required Set<int> companerosRegistradas,
  }) =>
      _copiar(
        companeros: companeros,
        plantasDeCompaneros: plantasDeCompaneros,
        companerosRegistradas: companerosRegistradas,
      );

  /// Un compañero registró esta planta mientras yo tenía la tarea abierta.
  Tarea conPlantaDeCompanero(int plantaId, String nombre) => _copiar(
        companeros: companeros.isEmpty ? [nombre] : companeros,
        plantasDeCompaneros: {...plantasDeCompaneros, plantaId: nombre},
        companerosRegistradas: {...companerosRegistradas, plantaId},
      );

  /// Copia con fotos tomadas en el celular (+1 al tomar, -1 al quitar o al subir).
  Tarea conFotosLocales(int cantidad) => _copiar(fotosLocales: cantidad < 0 ? 0 : cantidad);

  Tarea _copiar({
    int? fotosLocales,
    String? estado,
    Set<int>? plantasRegistradas,
    bool? registroLote,
    List<RegistroAnulado>? anulados,
    List<InsumoTarea>? insumos,
    bool? fueraDePlazo,
    int? pendientesSync,
    String? ultimoRegistroUuid,
    List<String>? companeros,
    Map<int, String>? plantasDeCompaneros,
    Set<int>? companerosRegistradas,
  }) {
    return Tarea(
      id: id,
      estado: estado ?? this.estado,
      tipoTarea: tipoTarea,
      tipoTareaId: tipoTareaId,
      appRegistro: appRegistro,
      titulo: titulo,
      prioridad: prioridad,
      loteId: loteId,
      loteNombre: loteNombre,
      plantas: plantas,
      campos: campos,
      plantasRegistradas: plantasRegistradas ?? this.plantasRegistradas,
      registroLote: registroLote ?? this.registroLote,
      anulados: anulados ?? this.anulados,
      insumos: insumos ?? this.insumos,
      fechaInicio: fechaInicio,
      fechaFin: fechaFin,
      horaInicio: horaInicio,
      horaFin: horaFin,
      color: color,
      observacion: observacion,
      fueraDePlazo: fueraDePlazo ?? this.fueraDePlazo,
      pendientesSync: pendientesSync ?? this.pendientesSync,
      fotosMinimas: fotosMinimas,
      fotosVisibles: fotosVisibles,
      fotos: fotos,
      fotosLocales: fotosLocales ?? this.fotosLocales,
      ultimoRegistroUuid: ultimoRegistroUuid ?? this.ultimoRegistroUuid,
      ultimosPorPlanta: ultimosPorPlanta,
      companeros: companeros ?? this.companeros,
      plantasDeCompaneros: plantasDeCompaneros ?? this.plantasDeCompaneros,
      companerosRegistradas: companerosRegistradas ?? this.companerosRegistradas,
    );
  }

  factory Tarea.fromJson(Map<String, dynamic> json) {
    // Último registro (mayor id) de cada planta; clave 0 = todo el lote
    final ultimos = <int, Map<dynamic, dynamic>>{};
    for (final r in (json['registros'] as List<dynamic>?) ?? const []) {
      if (r is! Map) continue;
      final clave = (r['planta_id'] as num?)?.toInt() ?? 0;
      final id = (r['id'] as num?)?.toInt() ?? 0;
      final previo = ultimos[clave];
      if (previo == null || ((previo['id'] as num?)?.toInt() ?? 0) < id) ultimos[clave] = r;
    }

    final registradas = <int>{};
    final anulados = <RegistroAnulado>[];
    var lote = false;
    ultimos.forEach((clave, r) {
      if (r['estado'] == 'ANULADO') {
        anulados.add(RegistroAnulado(
          plantaId: clave == 0 ? null : clave,
          plantaCodigo: r['codigo_planta']?.toString(),
          motivo: r['motivo_anulacion']?.toString(),
        ));
      } else if (clave == 0) {
        lote = true;
      } else {
        registradas.add(clave);
      }
    });

    // Último registro vigente (mayor id, no anulado) → la foto de la tarjeta va con él
    final vigentes = ultimos.values.where((r) => r['estado'] != 'ANULADO').toList()
      ..sort((a, b) => ((a['id'] as num?)?.toInt() ?? 0).compareTo((b['id'] as num?)?.toInt() ?? 0));
    final ultimoUuid = vigentes.isEmpty ? null : vigentes.last['uuid']?.toString();

    final inicio = _fecha(json['fecha_inicio']);
    final fotos = ((json['fotos'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(FotoEvidencia.fromJson)
        .toList();
    return Tarea(
      id: (json['id'] as num).toInt(),
      estado: (json['estado'] ?? 'PENDIENTE').toString(),
      tipoTarea: (json['tipo'] ?? '').toString(),
      tipoTareaId: (json['tipo_tarea_id'] as num?)?.toInt() ?? 0,
      appRegistro: (json['app_registro'] ?? 'PRODUCCION').toString(),
      titulo: (json['titulo'] ?? json['tipo'] ?? '').toString(),
      prioridad: prioridadDesdeApi(json['prioridad'] as String?),
      loteId: (json['lote_id'] as num?)?.toInt() ?? 0,
      loteNombre: (json['lote'] ?? '').toString(),
      plantas: ((json['plantas'] as List<dynamic>?) ?? const [])
          .map((p) => PlantaTarea.fromJson(p as Map<String, dynamic>))
          .toList(),
      campos: ((json['campos'] as List<dynamic>?) ?? const [])
          .map((c) => CampoFormulario.fromJson(c as Map<String, dynamic>))
          .toList(),
      plantasRegistradas: registradas,
      registroLote: lote,
      anulados: anulados,
      insumos: ((json['insumos'] as List<dynamic>?) ?? const [])
          .map((i) => InsumoTarea.fromJson(i as Map<String, dynamic>))
          .toList(),
      fechaInicio: inicio ?? DateTime.now(),
      fechaFin: _fecha(json['fecha_fin']) ?? inicio ?? DateTime.now(),
      horaInicio: json['hora_inicio'] as String?,
      horaFin: json['hora_fin'] as String?,
      color: json['color'] as String?,
      observacion: json['observacion'] as String?,
      // v13 (si el ERP aún no lo tiene, llegan vacíos: las fotos no se piden)
      fotosMinimas: (json['fotos_minimas'] as num?)?.toInt() ?? 0,
      fotosVisibles: (json['fotos_visibles'] as num?)?.toInt() ??
          fotos.where((f) => !f.oculta).length,
      fotos: fotos,
      ultimoRegistroUuid: ultimoUuid,
      ultimosPorPlanta: {
        for (final e in ultimos.entries)
          if (e.key != 0) e.key: e.value,
      },
    );
  }

  static DateTime? _fecha(Object? valor) {
    if (valor == null) return null;
    return DateTime.tryParse(valor.toString());
  }
}