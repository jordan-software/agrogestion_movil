import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda el token de forma cifrada en el celular.
class SessionStorage {
  static const String _kToken = 'access_token';
  static const String _kRefresh = 'refresh_token';

  final FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<void> guardar({required String token, String? refreshToken}) async {
    await _storage.write(key: _kToken, value: token);
    if (refreshToken != null) {
      await _storage.write(key: _kRefresh, value: refreshToken);
    }
  }

  Future<String?> leerToken() => _storage.read(key: _kToken);

  Future<String?> leerRefresh() => _storage.read(key: _kRefresh);

  Future<void> limpiar() async {
    await _storage.delete(key: _kToken);
    await _storage.delete(key: _kRefresh);
  }
}