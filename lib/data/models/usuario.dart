/// Usuario autenticado (se arma con los datos que trae el token del login).
class Usuario {
  const Usuario({
    required this.id,
    required this.nombres,
    required this.apellidos,
    required this.correo,
    required this.rol,
    this.carrera,
  });

  final int id;
  final String nombres;
  final String apellidos;
  final String correo;
  final String rol;
  final String? carrera;

  String get primerNombre => nombres.trim().split(' ').first;

  String get iniciales {
    final n = nombres.trim().isNotEmpty ? nombres.trim()[0] : '';
    final a = apellidos.trim().isNotEmpty ? apellidos.trim()[0] : '';
    return (n + a).toUpperCase();
  }

  factory Usuario.desdeToken(Map<String, dynamic> payload) {
    return Usuario(
      id: int.tryParse('${payload['sub'] ?? 0}') ?? 0,
      nombres: (payload['nombres'] ?? '').toString(),
      apellidos: (payload['apellidos'] ?? '').toString(),
      correo: (payload['correo'] ?? '').toString(),
      rol: (payload['rol'] ?? '').toString(),
      carrera: payload['carrera']?.toString(),
    );
  }
}