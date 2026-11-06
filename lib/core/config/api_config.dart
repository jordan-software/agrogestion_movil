/// Configuración de la conexión con los backends.
class ApiConfig {
  ApiConfig._();

  /// Dirección de la PC donde corren los backends:
  ///  - Emulador Android:               10.0.2.2
  ///  - Teléfono físico (misma WiFi):   IP de la PC (ipconfig)
  static const String host = '192.168.100.99';

  /// backend-login (Freddy): login, refresh, logout.
  static const String authUrl = 'http://$host:3001';

  /// ERP agronómico (García): tareas, insumos y estado de las tareas.
  static const String erpUrl = 'http://$host:3006/agronomia';

  /// backend-produccion (Jordan): registros e historial.
  static const String produccionUrl = 'http://$host:3008';

  // backend-login
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';

  // ERP agronómico
  static const String misTareas = '/mis-tareas';

  // backend-produccion
  static const String registros = '/movil/registros';
  static const String historial = '/movil/registros/historial';

  /// Tiempo máximo de espera de cada petición.
  static const Duration timeout = Duration(seconds: 15);
}