import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../storage/session_storage.dart';

/// Error controlado que se puede mostrar al usuario.
class ApiException implements Exception {
  const ApiException(this.mensaje, {this.statusCode, this.sinConexion = false, this.codigo, this.datos});

  final String mensaje;
  final int? statusCode;

  /// Código de error que manda el servidor (p. ej. PLANTA_DE_COMPANERO).
  final String? codigo;

  /// Cuerpo del error tal como llegó (para leer datos extra, como el estudiante).
  final Map<String, dynamic>? datos;

  /// true = no se llegó al servidor (sin internet, timeout, servidor apagado).
  final bool sinConexion;

  bool get noAutorizado => statusCode == 401;

  /// Falla pasajera: conviene guardar local y reintentar después.
  /// (sin conexión o error 5xx del servidor)
  bool get esTemporal => sinConexion || (statusCode ?? 0) >= 500;

  @override
  String toString() => mensaje;
}

/// Cliente HTTP de la app.
/// - baseUrl: a qué backend se llama (login o producción).
/// - Si el token venció (401), lo renueva en backend-login y repite la petición.
class ApiClient {
  ApiClient({required String baseUrl, http.Client? client, SessionStorage? storage})
      : _baseUrl = baseUrl,
        _client = client ?? http.Client(),
        _storage = storage ?? SessionStorage();

  final String _baseUrl;
  final http.Client _client;
  final SessionStorage _storage;

  /// Si varias peticiones fallan a la vez, solo se hace UN refresh.
  static Future<bool>? _refrescando;

  Future<dynamic> get(String path, {bool auth = true}) {
    return _enviar(auth, (headers) => _client.get(_uri(path), headers: headers));
  }

  Future<dynamic> post(String path, Map<String, dynamic> body, {bool auth = true}) {
    return _enviar(
      auth,
      (headers) => _client.post(_uri(path), headers: headers, body: jsonEncode(body)),
    );
  }

  Future<dynamic> delete(String path, {bool auth = true}) {
    return _enviar(auth, (headers) => _client.delete(_uri(path), headers: headers));
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  /// POST multipart/form-data con un archivo JPEG (fotos de evidencia).
  /// La petición se arma de nuevo en cada intento (el archivo se vuelve a leer).
  Future<dynamic> postArchivo(
    String path, {
    required Map<String, String> campos,
    required String campoArchivo,
    required String rutaArchivo,
  }) {
    return _enviar(
      true,
      (headers) async {
        final peticion = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll(Map.of(headers)..remove('Content-Type'))
          ..fields.addAll(campos)
          ..files.add(await http.MultipartFile.fromPath(
            campoArchivo,
            rutaArchivo,
            filename: 'evidencia.jpg',
            contentType: MediaType('image', 'jpeg'),
          ));
        return http.Response.fromStream(await _client.send(peticion));
      },
      duracion: ApiConfig.timeoutSubida,
    );
  }

  /// Token actual (para pedir imágenes protegidas con Image.network).
  Future<String?> token() => _storage.leerToken();

  /// Envía la petición; si responde 401, renueva el token y la repite una vez.
  Future<dynamic> _enviar(
    bool auth,
    Future<http.Response> Function(Map<String, String> headers) peticion, {
    Duration duracion = ApiConfig.timeout,
  }) async {
    var resp = await _ejecutar(() async => peticion(await _headers(auth)), duracion);

    if (auth && resp.statusCode == 401 && await _renovarToken()) {
      resp = await _ejecutar(() async => peticion(await _headers(auth)), duracion);
    }
    return _procesar(resp);
  }

  /// Cabeceras: JSON + token (si la ruta lo necesita).
  Future<Map<String, String>> _headers(bool auth) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await _storage.leerToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<bool> _renovarToken() {
    return _refrescando ??= _hacerRefresh().whenComplete(() => _refrescando = null);
  }

  /// POST {authUrl}/auth/refresh → guarda el nuevo access_token y refresh_token.
  Future<bool> _hacerRefresh() async {
    final refresh = await _storage.leerRefresh();
    if (refresh == null) return false;

    try {
      final resp = await _client
          .post(
            Uri.parse('${ApiConfig.authUrl}${ApiConfig.refresh}'), // siempre al login
            headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({'refresh_token': refresh}),
          )
          .timeout(ApiConfig.timeout);

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        // Refresh vencido o sesión cerrada: hay que volver a iniciar sesión
        if (resp.statusCode == 401) await _storage.limpiar();
        return false;
      }

      final data = jsonDecode(utf8.decode(resp.bodyBytes));
      if (data is! Map || data['access_token'] is! String) return false;

      await _storage.guardar(
        token: data['access_token'] as String,
        refreshToken: data['refresh_token'] as String?,
      );
      return true;
    } catch (_) {
      return false; // sin conexión: se intentará en la próxima petición
    }
  }

  /// Ejecuta la petición y traduce los fallos de conexión.
  Future<http.Response> _ejecutar(
    Future<http.Response> Function() peticion, [
    Duration duracion = ApiConfig.timeout,
  ]) async {
    try {
      return await peticion().timeout(duracion);
    } on TimeoutException {
      throw const ApiException(
        'El servidor tardó demasiado en responder. Intenta de nuevo.',
        sinConexion: true,
      );
    } on http.ClientException {
      throw const ApiException(
        'No hay conexión con el servidor. Revisa tu internet.',
        sinConexion: true,
      );
    } catch (_) {
      throw const ApiException('No se pudo conectar con el servidor.', sinConexion: true);
    }
  }

  /// Devuelve el JSON si salió bien (2xx); si no, lanza ApiException con el mensaje.
  dynamic _procesar(http.Response resp) {
    dynamic cuerpo;
    if (resp.body.isNotEmpty) {
      try {
        cuerpo = jsonDecode(utf8.decode(resp.bodyBytes));
      } on FormatException {
        cuerpo = null;
      }
    }
    if (resp.statusCode >= 200 && resp.statusCode < 300) return cuerpo;
    throw ApiException(
      _mensajeError(cuerpo, resp.statusCode),
      statusCode: resp.statusCode,
      codigo: cuerpo is Map ? cuerpo['codigo']?.toString() : null,
      datos: cuerpo is Map ? Map<String, dynamic>.from(cuerpo) : null,
    );
  }

  String _mensajeError(dynamic cuerpo, int status) {
    String? mensaje;
    if (cuerpo is Map && cuerpo['message'] != null) {
      final m = cuerpo['message'];
      mensaje = m is List ? m.join('\n') : m.toString();
    }
    if (status == 401 && (mensaje == null || mensaje == 'Unauthorized')) {
      return 'Tu sesión expiró. Vuelve a iniciar sesión.';
    }
    if (mensaje != null && mensaje.isNotEmpty) return mensaje;
    if (status == 403) return 'No tienes permiso para realizar esta acción.';
    if (status == 429) return 'Demasiados intentos. Espera un momento.';
    if (status >= 500) return 'Error en el servidor. Intenta más tarde.';
    return 'Ocurrió un error inesperado ($status).';
  }
}