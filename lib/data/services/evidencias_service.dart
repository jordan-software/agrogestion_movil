import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/api_config.dart';
import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../local/fotos_pendientes_dao.dart';
import '../models/registro_request.dart';

/// Resultado de intentar finalizar una tarea en backend-produccion.
class ResultadoFinalizar {
  const ResultadoFinalizar({required this.finalizada, this.fotosFaltantes = 0});

  final bool finalizada;
  final int fotosFaltantes;
}

/// Fotos de evidencia (v13): se toman con la cámara, se comprimen en el celular,
/// esperan en la cola local y se suben directo al ERP (POST /agronomia/evidencias).
class EvidenciasService {
  EvidenciasService({ApiClient? erp, ApiClient? produccion, AppDatabase? db})
      : _erp = erp ?? ApiClient(baseUrl: ApiConfig.erpUrl),
        _produccion = produccion ?? ApiClient(baseUrl: ApiConfig.produccionUrl),
        _db = db ?? AppDatabase.instancia;

  final ApiClient _erp;
  final ApiClient _produccion;
  final AppDatabase _db;
  final _picker = ImagePicker();

  FotosPendientesDao get _dao => _db.fotosPendientesDao;

  /// Lado mayor y calidad que pide el contrato del ERP (queda en 200–500 KB).
  static const _ladoMaximo = 1600;
  static const _calidad = 80;

  // ------------------------------------------------------------ tomar y quitar

  /// Abre la cámara (no la galería: la evidencia es del momento), comprime la foto
  /// y la deja en la cola local. Devuelve el uuid de la foto, o null si el estudiante canceló.
  /// [borrador]: tomada en el formulario → no se sube hasta que se guarde el registro.
  Future<String?> tomar({required int tareaId, String? registroUuid, bool borrador = false}) async {
    final XFile? original = await _picker.pickImage(
      source: ImageSource.camera,
      // Lado mayor 1600 px (la cámara ajusta manteniendo la proporción)
      maxWidth: _ladoMaximo.toDouble(),
      maxHeight: _ladoMaximo.toDouble(),
      imageQuality: 95,
    );
    if (original == null) return null;

    final uuid = const Uuid().v4();
    final tomadaEn = DateTime.now();
    final carpeta = await _carpetaEvidencias();
    final destino = '${carpeta.path}/$uuid.jpg';

    // Compresión final: JPEG 80 y sin datos EXIF (ubicación). Como la foto ya mide
    // 1600 px o menos, minWidth/minHeight solo evitan que se agrande.
    final comprimida = await FlutterImageCompress.compressAndGetFile(
      original.path,
      destino,
      minWidth: _ladoMaximo,
      minHeight: _ladoMaximo,
      quality: _calidad,
      format: CompressFormat.jpeg,
      keepExif: false,
    );
    await _borrarSilencioso(original.path);

    if (comprimida == null) {
      throw const ApiException('No se pudo procesar la foto. Intenta tomarla de nuevo.');
    }

    await _dao.insertar(
      uuid: uuid,
      tareaId: tareaId,
      registroUuid: registroUuid,
      ruta: comprimida.path,
      tomadaEn: tomadaEn,
      borrador: borrador,
    );
    return uuid;
  }

  /// El estudiante quita una foto que todavía no se subió.
  Future<void> quitar(String uuid) => _dao.eliminar(uuid);

  /// Se guardó el registro: las fotos del formulario pasan a la cola de subida.
  Future<void> confirmar(Iterable<String> uuids) => _dao.confirmarBorradores(uuids);

  // ------------------------------------------------------------ subir y finalizar

  /// POST /agronomia/evidencias (multipart). Lanza ApiException si el ERP la rechaza.
  Future<void> subir(FotoPendienteFila foto) async {
    if (!await File(foto.ruta).exists()) {
      throw const ApiException('La foto ya no está en el celular.', statusCode: 410);
    }
    await _erp.postArchivo(
      ApiConfig.evidencias,
      campos: {
        'uuid': foto.uuid,
        'tarea_id': foto.tareaId.toString(),
        if (foto.registroUuid != null) 'registro_uuid': foto.registroUuid!,
        'tomada_en': RegistroRequest.fechaIso(foto.tomadaEn),
      },
      campoArchivo: 'archivo',
      rutaArchivo: foto.ruta,
    );
  }

  /// POST /movil/tareas/:id/finalizar (backend-produccion), después de subir las fotos.
  Future<ResultadoFinalizar> finalizar(int tareaId, DateTime fecha) async {
    final resp = await _produccion.post(
      ApiConfig.finalizarTarea(tareaId),
      {'fechaFinalizacion': RegistroRequest.fechaIso(fecha)},
    );
    final datos = resp is Map ? resp : const {};
    return ResultadoFinalizar(
      finalizada: datos['estadoTarea'] == 'FINALIZADA',
      fotosFaltantes: (datos['fotosFaltantes'] as num?)?.toInt() ?? 0,
    );
  }

  /// Token para mostrar las fotos ya subidas (Image.network con Authorization).
  Future<String?> token() => _erp.token();

  // ------------------------------------------------------------ copias de fotos ya subidas

  /// Copia en el celular de una foto que ya está en el ERP (si se tomó en este celular).
  /// Sirve para verla igual con o sin internet.
  static Future<File?> copiaLocal(String uuid) async {
    if (uuid.isEmpty) return null;
    try {
      final base = await getApplicationDocumentsDirectory();
      final archivo = File('${base.path}/evidencias/subidas/$uuid.jpg');
      return await archivo.exists() ? archivo : null;
    } catch (_) {
      return null;
    }
  }

  /// Borra las copias de fotos subidas con más de [dias] días (para no llenar el celular).
  static Future<void> limpiarCopias({int dias = 60}) async {
    try {
      final base = await getApplicationDocumentsDirectory();
      final carpeta = Directory('${base.path}/evidencias/subidas');
      if (!await carpeta.exists()) return;
      final limite = DateTime.now().subtract(Duration(days: dias));
      await for (final f in carpeta.list()) {
        if (f is File && (await f.lastModified()).isBefore(limite)) await f.delete();
      }
    } catch (_) {
      // No es importante: se intenta la próxima vez.
    }
  }

  // ------------------------------------------------------------ ayudantes

  Future<Directory> _carpetaEvidencias() async {
    final base = await getApplicationDocumentsDirectory();
    final carpeta = Directory('${base.path}/evidencias');
    if (!await carpeta.exists()) await carpeta.create(recursive: true);
    return carpeta;
  }

  Future<void> _borrarSilencioso(String ruta) async {
    try {
      final archivo = File(ruta);
      if (await archivo.exists()) await archivo.delete();
    } catch (_) {
      // La foto temporal de la cámara la limpia el sistema igual.
    }
  }
}
