import 'package:intl/intl.dart';

/// Insumo usado en la tarea: cantidad ACUMULADA de toda la tarea (no solo de una planta).
class InsumoUsado {
  const InsumoUsado({required this.insumoId, required this.cantidadUsada});

  final int insumoId;
  final double cantidadUsada;

  Map<String, dynamic> toJson() => {'insumo_id': insumoId, 'cantidad_usada': cantidadUsada};

  factory InsumoUsado.fromJson(Map<String, dynamic> json) => InsumoUsado(
        insumoId: (json['insumo_id'] as num).toInt(),
        cantidadUsada: (json['cantidad_usada'] as num).toDouble(),
      );
}

/// Datos que se envían a POST /movil/registros (o se guardan en el celular sin conexión).
class RegistroRequest {
  const RegistroRequest({
    required this.uuid,
    required this.tareaId,
    required this.fechaRealizacion,
    required this.valores,
    this.plantaId,
    this.insumos = const [],
  });

  final String uuid;
  final int tareaId;

  /// Solo en tareas con plantas; en tareas de todo el lote va vacío.
  final int? plantaId;

  /// Hora real en que el estudiante terminó (se envía con la zona horaria).
  final DateTime fechaRealizacion;

  /// Valores por columna: { 'entero_1': 25, 'texto_1': 'FLOR_ABIERTA', 'descripcion': '...' }
  final Map<String, Object> valores;

  final List<InsumoUsado> insumos;

  Map<String, dynamic> toJson() => {
        'uuid': uuid,
        'tareaId': tareaId,
        if (plantaId != null) 'plantaId': plantaId,
        'fechaRealizacion': fechaIso(fechaRealizacion),
        'valores': valores,
        if (insumos.isNotEmpty) 'insumos': insumos.map((i) => i.toJson()).toList(),
      };

  /// 2026-11-03T10:30:00-05:00 (hora local + zona)
  static String fechaIso(DateTime fecha) {
    final local = fecha.toLocal();
    final zona = local.timeZoneOffset;
    final signo = zona.isNegative ? '-' : '+';
    final horas = zona.inHours.abs().toString().padLeft(2, '0');
    final minutos = (zona.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return "${DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(local)}$signo$horas:$minutos";
  }
}