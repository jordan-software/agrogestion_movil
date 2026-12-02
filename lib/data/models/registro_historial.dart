import 'foto_evidencia.dart';
import 'tarea.dart';

/// En qué punto está el registro.
enum EstadoEnvio {
  enviado, // ya está en la nube (REGISTRADO)
  validado, // el docente lo validó (VALIDADO)
  anulado, // el docente lo anuló (ANULADO): se corrige con un registro nuevo
  pendiente, // guardado en el celular, esperando conexión
  rechazado, // el servidor no lo aceptó
}

/// Un dato del registro listo para mostrar: "Peso total: 12,5 kg".
class DatoRegistro {
  const DatoRegistro({
    required this.etiqueta,
    required this.valor,
    this.unidad,
    this.esLargo = false,
    this.clave,
    this.crudo,
  });

  final String etiqueta;
  final String valor;
  final String? unidad;
  final bool esLargo; // observaciones: se muestra en varias líneas

  /// Columna del registro (entero_1, texto_2, observaciones…) y su valor tal cual
  /// se guardó: sirven para llenar el formulario al editar.
  final String? clave;
  final String? crudo;

  String get valorConUnidad => unidad == null ? valor : '$valor $unidad';

  factory DatoRegistro.fromJson(Map<String, dynamic> json) => DatoRegistro(
        etiqueta: (json['etiqueta'] ?? '').toString(),
        valor: (json['valor'] ?? '').toString(),
        unidad: json['unidad']?.toString(),
        esLargo: json['clave'] == 'observaciones',
        clave: json['clave']?.toString(),
        crudo: json['crudo']?.toString(),
      );
}

/// Un registro del historial (venga del servidor o del celular).
class RegistroHistorial {
  const RegistroHistorial({
    this.id,
    this.uuid,
    required this.estado,
    required this.fechaRealizacion,
    required this.fechaRegistro,
    required this.fueraDePlazo,
    required this.tareaId,
    required this.tipoTarea,
    required this.etapa,
    this.estadoTarea,
    this.fechaFin,
    required this.loteCodigo,
    required this.loteNombre,
    this.plantaCodigo,
    this.plantaId,
    required this.datos,
    this.mensajeError,
    this.fotos = const [],
    this.fotosMinimas = 0,
  });

  final int? id; // null = todavía no llega al servidor
  final String? uuid;
  final EstadoEnvio estado;
  final DateTime fechaRealizacion; // día en que se hizo la actividad
  final DateTime fechaRegistro; // cuándo se guardó (en el servidor o en el celular)
  final bool fueraDePlazo;
  final int tareaId;
  final String tipoTarea;
  final Etapa etapa;
  final String? estadoTarea; // PENDIENTE | EN_PROCESO | FINALIZADA | CANCELADA
  final DateTime? fechaFin;
  final String loteCodigo;
  final String loteNombre;
  final String? plantaCodigo;
  final int? plantaId;
  final List<DatoRegistro> datos;

  /// v13: fotos de evidencia de la tarea (las ocultas vienen marcadas).
  final List<FotoEvidencia> fotos;
  final int fotosMinimas;

  /// Se puede editar mientras el docente no lo valide ni lo anule.
  /// - En la nube: mientras el docente no lo valide ni lo anule.
  /// - En el celular (sin enviar o rechazado): siempre, se corrige antes de subirlo.
  bool get editable =>
      local || (estado == EstadoEnvio.enviado && id != null && estadoTarea != 'CANCELADA');

  /// Rechazado: motivo del servidor · Anulado: motivo que escribió el docente.
  final String? mensajeError;

  /// Está en el celular (no llegó a la nube).
  bool get local => estado == EstadoEnvio.pendiente || estado == EstadoEnvio.rechazado;

  factory RegistroHistorial.fromJson(Map<String, dynamic> json) {
    final tarea = (json['tarea'] as Map?) ?? const {};
    final lote = (json['lote'] as Map?) ?? const {};
    final planta = json['planta'] as Map?;
    final datos = (json['datos'] as List?) ?? const [];
    final fotos = (tarea['fotos'] as List?) ?? const [];

    final realizacion = DateTime.tryParse('${json['fechaRealizacion']}');
    final registro = DateTime.tryParse('${json['fechaRegistro']}') ?? realizacion ?? DateTime.now();

    return RegistroHistorial(
      id: (json['id'] as num?)?.toInt(),
      uuid: json['uuid'] as String?,
      estado: switch (json['estado']) {
        'VALIDADO' => EstadoEnvio.validado,
        'ANULADO' => EstadoEnvio.anulado,
        _ => EstadoEnvio.enviado,
      },
      fechaRealizacion: realizacion ?? registro,
      fechaRegistro: registro,
      fueraDePlazo: json['fueraDePlazo'] == true,
      tareaId: (tarea['id'] as num?)?.toInt() ?? 0,
      tipoTarea: (tarea['tipo'] ?? '').toString(),
      etapa: etapaDesdeApi(tarea['etapa'] as String?),
      estadoTarea: tarea['estado']?.toString(),
      fechaFin: DateTime.tryParse('${tarea['fechaFin']}'),
      loteCodigo: (lote['codigo'] ?? '').toString(),
      loteNombre: (lote['nombre'] ?? '').toString(),
      plantaCodigo: planta?['codigo']?.toString(),
      plantaId: (planta?['id'] as num?)?.toInt(),
      datos: datos.map((e) => DatoRegistro.fromJson(e as Map<String, dynamic>)).toList(),
      mensajeError: json['motivoAnulacion'] as String?,
      fotos: fotos.whereType<Map<String, dynamic>>().map(FotoEvidencia.fromJson).toList(),
      fotosMinimas: (tarea['fotosMinimas'] as num?)?.toInt() ?? 0,
    );
  }
}
