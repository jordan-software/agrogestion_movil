import '../../core/config/api_config.dart';

/// Foto de evidencia ya subida al ERP (viene en mis-tareas → fotos: [...]).
class FotoEvidencia {
  const FotoEvidencia({
    required this.id,
    required this.uuid,
    required this.url,
    required this.urlMiniatura,
    this.registroId,
    this.oculta = false,
    this.motivoOcultar,
    this.tomadaEn,
  });

  final int id;
  final String uuid;

  /// Rutas del ERP ("/agronomia/evidencias/15/archivo"); piden el token.
  final String url;
  final String urlMiniatura;

  /// Planta que muestra la foto (null = foto general de la tarea).
  final int? registroId;

  /// El docente la ocultó: no cuenta para el mínimo.
  final bool oculta;
  final String? motivoOcultar;
  final DateTime? tomadaEn;

  /// Dirección completa para Image.network.
  String get urlCompleta => _completa(url);
  String get urlMiniaturaCompleta => _completa(urlMiniatura);

  static String _completa(String ruta) =>
      ruta.startsWith('http') ? ruta : '${ApiConfig.erpRaiz}$ruta';

  factory FotoEvidencia.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num).toInt();
    final url = (json['url'] ?? '/agronomia/evidencias/$id/archivo').toString();
    return FotoEvidencia(
      id: id,
      uuid: (json['uuid'] ?? '').toString(),
      url: url,
      urlMiniatura: (json['url_miniatura'] ?? '$url?tam=miniatura').toString(),
      registroId: (json['registro_id'] as num?)?.toInt(),
      oculta: json['oculta'] == true,
      motivoOcultar: json['motivo_ocultar']?.toString(),
      tomadaEn: json['tomada_en'] == null ? null : DateTime.tryParse(json['tomada_en'].toString()),
    );
  }
}
