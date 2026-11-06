/// Planta del lote para elegir en el formulario (GET /movil/tareas/:id/plantas).
class PlantaOpcion {
  const PlantaOpcion({
    required this.id,
    required this.codigo,
    required this.estado,
    required this.registrada,
  });

  final int id;
  final String codigo;
  final String estado;
  final bool registrada;

  factory PlantaOpcion.fromJson(Map<String, dynamic> json) => PlantaOpcion(
        id: json['id'] as int,
        codigo: json['codigo'] as String,
        estado: (json['estado'] ?? '').toString(),
        registrada: json['registrada'] == true,
      );
}