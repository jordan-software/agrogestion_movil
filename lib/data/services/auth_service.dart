import 'dart:convert';

import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../models/usuario.dart';

/// Login, sesión guardada y logout contra backend-login.
class AuthService {
    AuthService({ApiClient? api, SessionStorage? storage})
      : _api = api ?? ApiClient(baseUrl: ApiConfig.authUrl),
        _storage = storage ?? SessionStorage();

  final ApiClient _api;
  final SessionStorage _storage;

  /// POST /auth/login
  Future<Usuario> login(String correo, String password) async {
    final resp = await _api.post(
      ApiConfig.login,
      {
        'correo': correo.trim(),
        'password': password,
        'cliente': 'movil', // tu token_session distingue 'web' y 'movil'
      },
      auth: false,
    );

    final token = _buscar(resp, const ['access_token', 'accessToken', 'token']);
    if (token == null) {
      throw const ApiException('El servidor no devolvió un token de acceso.');
    }
    final payload = decodificarToken(token);
    if (payload == null) {
      throw const ApiException('El token recibido no es válido.');
    }

    await _storage.guardar(
      token: token,
      refreshToken: _buscar(resp, const ['refresh_token', 'refreshToken']),
    );
    return Usuario.desdeToken(payload);
  }

  /// Si hay sesión guardada, devuelve el usuario (para no pedir login otra vez).
  /// Si el token venció pero existe refresh_token, la sesión sigue:
  /// el ApiClient lo renovará automáticamente en la primera petición.
  Future<Usuario?> sesionActiva() async {
    final token = await _storage.leerToken();
    if (token == null) return null;

    final payload = decodificarToken(token);
    if (payload == null) return null;

    final exp = payload['exp'];
    if (exp is num) {
      final vence = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
      final vencido = DateTime.now().isAfter(vence);
      // Token vencido y sin refresh_token: hay que iniciar sesión de nuevo
      if (vencido && await _storage.leerRefresh() == null) {
        await _storage.limpiar();
        return null;
      }
    }
    return Usuario.desdeToken(payload);
  }

  /// POST /auth/logout (cierra la sesión en el servidor) y borra el token local.
  Future<void> cerrarSesion() async {
    try {
      await _api.post(ApiConfig.logout, {});
    } catch (_) {
      // Si no hay conexión, igual cerramos la sesión en el celular
    }
    await _storage.limpiar();
  }

  /// Lee el contenido (payload) del JWT sin necesidad del servidor.
  static Map<String, dynamic>? decodificarToken(String token) {
    final partes = token.split('.');
    if (partes.length != 3) return null;
    try {
      final json = utf8.decode(base64Url.decode(base64Url.normalize(partes[1])));
      final data = jsonDecode(json);
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  /// Busca el token en la respuesta: { access_token } o { data: { access_token } }.
  String? _buscar(dynamic resp, List<String> claves) {
    if (resp is! Map) return null;
    for (final clave in claves) {
      final valor = resp[clave];
      if (valor is String && valor.isNotEmpty) return valor;
    }
    final data = resp['data'];
    return data is Map ? _buscar(data, claves) : null;
  }
}