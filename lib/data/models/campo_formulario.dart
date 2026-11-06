/// Tipo de dato de un campo, según su columna (entero_1, decimal_1, texto_1, fecha_1...).
enum TipoCampo { entero, decimal, texto, opciones, fecha }

class OpcionCampo {
  const OpcionCampo({required this.valor, required this.etiqueta});

  final String valor; // lo que se guarda (ej. FLOR_ABIERTA)
  final String etiqueta; // lo que ve el estudiante (ej. Flor abierta)

  factory OpcionCampo.fromJson(Map<String, dynamic> json) => OpcionCampo(
        valor: json['valor'].toString(),
        etiqueta: json['etiqueta'].toString(),
      );

  Map<String, dynamic> toJson() => {'valor': valor, 'etiqueta': etiqueta};
}

/// Un campo del formulario: viene del ERP (tipos_tarea_campos) dentro de cada tarea.
class CampoFormulario {
  const CampoFormulario({
    required this.campo,
    required this.etiqueta,
    required this.tipo,
    required this.obligatorio,
    this.unidad,
    this.opciones = const [],
  });

  /// Columna de la tabla registros: entero_1, texto_1, fecha_1...
  final String campo;
  final String etiqueta;
  final TipoCampo tipo;
  final bool obligatorio;
  final String? unidad;
  final List<OpcionCampo> opciones;

  /// Clave con la que se envía el valor (la misma columna).
  String get clave => campo;

  /// fecha_1 = fecha de realización: la pone la app, no se muestra como campo.
  bool get esFechaRealizacion => campo == 'fecha_1';

  /// Solo "Observaciones" es de varias líneas, y se agrega aparte.
  bool get esLargo => false;

  factory CampoFormulario.fromJson(Map<String, dynamic> json) {
    final campo = json['campo'].toString();
    final opciones = (json['opciones'] as List<dynamic>? ?? [])
        .map((o) => OpcionCampo.fromJson(o as Map<String, dynamic>))
        .toList();

    TipoCampo tipo;
    if (opciones.isNotEmpty) {
      tipo = TipoCampo.opciones;
    } else if (campo.startsWith('entero')) {
      tipo = TipoCampo.entero;
    } else if (campo.startsWith('decimal')) {
      tipo = TipoCampo.decimal;
    } else if (campo.startsWith('fecha')) {
      tipo = TipoCampo.fecha;
    } else {
      tipo = TipoCampo.texto;
    }

    return CampoFormulario(
      campo: campo,
      etiqueta: json['etiqueta'].toString(),
      tipo: tipo,
      obligatorio: json['obligatorio'] == true,
      unidad: json['unidad'] as String?,
      opciones: opciones,
    );
  }
}