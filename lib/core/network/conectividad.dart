import 'package:connectivity_plus/connectivity_plus.dart';

/// Indica si el celular tiene alguna red (WiFi / datos móviles).
/// Ojo: tener WiFi no garantiza llegar al servidor; por eso, si la petición
/// falla igual, los servicios también guardan en local.
class Conectividad {
  Conectividad._();

  static final _connectivity = Connectivity();

  static bool _hayRed(List<ConnectivityResult> resultados) =>
      resultados.any((r) => r != ConnectivityResult.none);

  static Future<bool> hayRed() async {
    try {
      return _hayRed(await _connectivity.checkConnectivity());
    } catch (_) {
      return true; // si no se puede saber, se intenta la petición
    }
  }

  /// Emite true/false cada vez que cambia la conexión.
  static Stream<bool> get cambios =>
      _connectivity.onConnectivityChanged.map(_hayRed).distinct();
}