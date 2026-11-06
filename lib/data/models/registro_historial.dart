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
  });

  final String etiqueta;
  final String valor;
  final String? unidad;
  final bool esLargo; // observaciones: se muestra en varias líneas

  String get valorConUnidad => unidad == null ? valor : '$valor $unidad';

  factory DatoRegistro.fromJson(Map<String, dynamic> json) => DatoRegistro(
        etiqueta: (json['etiqueta'] ?? '').toString(),
        valor: (json['valor'] ?? '').toString(),
        unidad: json['unidad']?.toString(),
        esLargo: json['clave'] == 'observaciones',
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
    required this.datos,
    this.mensajeError,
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
  final List<DatoRegistro> datos;

  /// Rechazado: motivo del servidor · Anulado: motivo que escribió el docente.
  final String? mensajeError;

  /// Está en el celular (no llegó a la nube).
  bool get local => estado == EstadoEnvio.pendiente || estado == EstadoEnvio.rechazado;

  factory RegistroHistorial.fromJson(Map<String, dynamic> json) {
    final tarea = (json['tarea'] as Map?) ?? const {};
    final lote = (json['lote'] as Map?) ?? const {};
    final planta = json['planta'] as Map?;
    final datos = (json['datos'] as List?) ?? const [];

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
      datos: datos.map((e) => DatoRegistro.fromJson(e as Map<String, dynamic>)).toList(),
      mensajeError: json['motivoAnulacion'] as String?,
    );
  }
}
