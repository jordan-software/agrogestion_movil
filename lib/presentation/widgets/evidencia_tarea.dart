import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../data/local/fotos_pendientes_dao.dart';
import '../../data/models/foto_evidencia.dart';
import '../../data/models/tarea.dart';
import '../../data/services/evidencias_service.dart';

/// Fotos de evidencia de la tarea (v13): contador «Fotos: N de M», miniaturas
/// (subidas y en el celular), fotos ocultadas por el docente y botón «Tomar foto».
class EvidenciaTarea extends StatefulWidget {
  const EvidenciaTarea({
    super.key,
    required this.tarea,
    required this.onTomarFoto,
    required this.onQuitarFoto,
    this.subidas,
    this.onBorrarSubida,
  });

  final Tarea tarea;
  final VoidCallback onTomarFoto;
  final ValueChanged<String> onQuitarFoto; // uuid de la foto local

  /// Al editar: fotos ya subidas que siguen en pantalla (si no, las de la tarea).
  final List<FotoEvidencia>? subidas;

  /// Al editar: borrar una foto ya subida (null = no se muestra la X).
  final ValueChanged<FotoEvidencia>? onBorrarSubida;

  @override
  State<EvidenciaTarea> createState() => _EvidenciaTareaState();
}

class _EvidenciaTareaState extends State<EvidenciaTarea> {
  late final Future<String?> _token = EvidenciasService().token();
  late Stream<List<FotoPendienteFila>> _locales;

  FotosPendientesDao get _dao => AppDatabase.instancia.fotosPendientesDao;

  @override
  void initState() {
    super.initState();
    _locales = _dao.vigilarDeTarea(widget.tarea.id);
  }

  @override
  void didUpdateWidget(covariant EvidenciaTarea anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.tarea.id != widget.tarea.id) _locales = _dao.vigilarDeTarea(widget.tarea.id);
  }

  @override
  Widget build(BuildContext context) {
    final tarea = widget.tarea;
    final subidas = (widget.subidas ?? tarea.fotos).where((f) => !f.oculta).toList();

    return StreamBuilder<List<FotoPendienteFila>>(
      stream: _locales,
      builder: (context, snap) {
        final locales = snap.data ?? const <FotoPendienteFila>[];
        final borradores = locales.where((f) => f.estado == 'BORRADOR').length;
        final enCola = locales.where((f) => f.estado == 'PENDIENTE').length;
        final rechazadas = locales.where((f) => f.estado == 'ERROR').toList();
        final total = subidas.length + enCola + borradores;
        final cumple = total >= tarea.fotosMinimas;
        final puedeTomar = tarea.estado != 'FINALIZADA' && total < Tarea.maxFotos;
        final color = !tarea.pideFotos || cumple ? AppColors.secondaryDark : AppColors.tertiary;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.neutral,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(cumple ? Icons.photo_camera : Icons.photo_camera_outlined, size: 18, color: color),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Evidencia de la tarea',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    tarea.pideFotos
                        ? 'Fotos: $total de ${tarea.fotosMinimas}'
                        : 'Fotos: $total (opcional)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
                  ),
                ],
              ),
              if (tarea.pideFotos && !cumple) ...[
                const SizedBox(height: 4),
                Text(
                  'Toma ${tarea.fotosMinimas - total == 1 ? 'una foto' : '${tarea.fotosMinimas - total} fotos'} '
                  'que muestre${tarea.fotosMinimas - total == 1 ? '' : 'n'} el trabajo hecho para completar la tarea.',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textoSecundario),
                ),
              ],
              if (subidas.isNotEmpty || locales.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 72,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in subidas)
                        MiniaturaEvidencia(
                          foto: f,
                          token: _token,
                          onQuitar: widget.onBorrarSubida == null ? null : () => widget.onBorrarSubida!(f),
                        ),
                      for (final f in locales)
                        _MiniaturaLocal(foto: f, onQuitar: () => widget.onQuitarFoto(f.uuid)),
                    ],
                  ),
                ),
              ],
              for (final f in rechazadas) ...[
                const SizedBox(height: 6),
                _Nota(
                  icono: Icons.error_outline,
                  color: AppColors.error,
                  texto: 'Foto rechazada: ${f.ultimoError ?? 'error del servidor'}. Quítala y toma otra.',
                ),
              ],
              for (final f in tarea.fotosOcultas) ...[
                const SizedBox(height: 6),
                _Nota(
                  icono: Icons.visibility_off_outlined,
                  color: AppColors.error,
                  texto: 'El docente ocultó una foto: ${f.motivoOcultar ?? 'sin motivo indicado'}',
                ),
              ],
              if (borradores > 0) ...[
                const SizedBox(height: 6),
                _Nota(
                  icono: Icons.save_outlined,
                  color: AppColors.textoSecundario,
                  texto: borradores == 1
                      ? 'La foto se enviará al guardar el registro.'
                      : 'Las $borradores fotos se enviarán al guardar el registro.',
                ),
              ],
              if (enCola > 0) ...[
                const SizedBox(height: 6),
                _Nota(
                  icono: Icons.cloud_off_outlined,
                  color: AppColors.tertiary,
                  texto: enCola == 1
                      ? '1 foto en el celular · se enviará automáticamente'
                      : '$enCola fotos en el celular · se enviarán automáticamente',
                ),
              ],
              if (puedeTomar) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onTomarFoto,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: Text(total == 0 ? 'Tomar foto' : 'Tomar otra foto'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Foto ya subida al ERP: se pide con el token de la sesión. Al tocarla se ve en grande.
class MiniaturaEvidencia extends StatelessWidget {
  const MiniaturaEvidencia({super.key, required this.foto, required this.token, this.onQuitar});

  final FotoEvidencia foto;
  final Future<String?> token;
  final VoidCallback? onQuitar;

  Map<String, String> _cabeceras(String? t) => t == null ? const {} : {'Authorization': 'Bearer $t'};

  void _ver(BuildContext context, String? t) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(
          child: Image.network(
            foto.urlCompleta,
            headers: _cabeceras(t),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No se pudo cargar la foto.'),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: token,
      builder: (context, snap) {
        final t = snap.data;
        return _Marco(
          onTap: () => _ver(context, t),
          onQuitar: onQuitar,
          borde: foto.oculta ? AppColors.error : AppColors.borde,
          insignia: foto.oculta
              ? const Icon(Icons.visibility_off, size: 14, color: AppColors.error)
              : const Icon(Icons.cloud_done, size: 14, color: AppColors.secondaryDark),
          child: snap.connectionState != ConnectionState.done
              ? const SizedBox.shrink()
              : Image.network(
                  foto.urlMiniaturaCompleta,
                  headers: _cabeceras(t),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.image_not_supported_outlined, color: AppColors.textoSecundario),
                ),
        );
      },
    );
  }
}

/// Foto que sigue en el celular: se puede quitar antes de que se suba.
class _MiniaturaLocal extends StatelessWidget {
  const _MiniaturaLocal({required this.foto, required this.onQuitar});

  final FotoPendienteFila foto;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final rechazada = foto.estado == 'ERROR';
    final borrador = foto.estado == 'BORRADOR';
    return _Marco(
      borde: rechazada ? AppColors.error : (borrador ? AppColors.borde : AppColors.tertiary),
      insignia: Icon(
        rechazada ? Icons.error : (borrador ? Icons.edit_outlined : Icons.cloud_off),
        size: 14,
        color: rechazada
            ? AppColors.error
            : (borrador ? AppColors.textoSecundario : AppColors.tertiary),
      ),
      onQuitar: onQuitar,
      child: Image.file(
        File(foto.ruta),
        fit: BoxFit.cover,
        cacheWidth: 200,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.image_not_supported_outlined, color: AppColors.textoSecundario),
      ),
    );
  }
}

/// Cuadro de 72 px con la miniatura, una insignia y (opcional) el botón de quitar.
class _Marco extends StatelessWidget {
  const _Marco({
    required this.child,
    required this.insignia,
    this.borde = AppColors.borde,
    this.onTap,
    this.onQuitar,
  });

  final Widget child;
  final Widget insignia;
  final Color borde;
  final VoidCallback? onTap;
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: 72,
              height: 72,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borde, width: 1.5),
              ),
              child: child,
            ),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: insignia,
            ),
          ),
          if (onQuitar != null)
            Positioned(
              right: 2,
              top: 2,
              child: InkWell(
                onTap: onQuitar,
                customBorder: const CircleBorder(),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Nota extends StatelessWidget {
  const _Nota({required this.icono, required this.color, required this.texto});

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(texto, style: TextStyle(fontSize: 12.5, color: color))),
      ],
    );
  }
}
