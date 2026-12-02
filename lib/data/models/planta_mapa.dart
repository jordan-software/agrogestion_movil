/// Planta del lote con su posición (GET /agronomia/lotes/:id/plantas), para dibujar el mapa.
class PlantaMapa {
  const PlantaMapa({
    required this.id,
    required this.codigo,
    required this.estado,
    this.fila,
    this.columna,
  });

  final int id;
  final String codigo;

  /// ACTIVA · EN_PRODUCCION · ENFERMA · INACTIVA
  final String estado;

  /// Posición en el lote (los lotes antiguos no la tienen).
  final int? fila;
  final int? columna;

  bool get inactiva => estado == 'INACTIVA';
  bool get ubicada => fila != null && columna != null;

  factory PlantaMapa.fromJson(Map<String, dynamic> json) => PlantaMapa(
        id: (json['id'] as num).toInt(),
        codigo: (json['codigo_planta'] ?? json['codigo'] ?? '').toString(),
        estado: (json['estado_planta'] ?? json['estado'] ?? '').toString(),
        fila: (json['fila'] as num?)?.toInt(),
        columna: (json['columna'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'codigo_planta': codigo,
        'estado_planta': estado,
        'fila': fila,
        'columna': columna,
      };
}
