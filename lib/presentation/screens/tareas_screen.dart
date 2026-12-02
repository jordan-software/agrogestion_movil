import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/app_database.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/tarea.dart';
import '../../data/models/usuario.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/evidencias_service.dart';
import '../../data/services/registros_service.dart';
import '../../data/services/sincronizacion_service.dart';
import '../../data/services/tareas_service.dart';
import '../widgets/estado_sincronizacion.dart';
import '../widgets/registro_form_sheet.dart';
import '../widgets/tarea_card.dart';
import 'login_screen.dart';

/// Filtros de la pantalla de tareas (solo tareas por hacer).
/// Las realizadas se consultan en la pestaña Historial.
enum FiltroTareas { todas, pendientes, enProgreso, vencidas }

/// Pantalla principal del estudiante: tareas asignadas (ERP) que aún debe realizar.
class TareasScreen extends StatefulWidget {
  const TareasScreen({super.key, required this.usuario});

  final Usuario usuario;

  @override
  State<TareasScreen> createState() => _TareasScreenState();
}

class _TareasScreenState extends State<TareasScreen> with WidgetsBindingObserver {
  final _tareasService = TareasService();
  final _auth = AuthService();
  final _evidencias = EvidenciasService();
  final _sync = SincronizacionService.instancia;
  StreamSubscription<int>? _escuchaSync;

  List<Tarea>? _tareas; // null = todavía no se cargó nunca
  Object? _error;
  bool _cargando = true;
  bool _actualizando = false;
  bool _enCurso = false;
  FiltroTareas _filtro = FiltroTareas.todas;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _escuchaSync = _sync.alSubir.listen((_) => _cargar(silencioso: true));
    _sync.iniciar();
    _cargar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _escuchaSync?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cargar(silencioso: true);
  }

  /// 1) Sube lo pendiente  2) Trae las tareas del ERP (o de la caché).
  Future<void> _cargar({bool silencioso = false}) async {
    if (_enCurso) return;
    _enCurso = true;
    setState(() {
      if (silencioso && _tareas != null) {
        _actualizando = true;
      } else {
        _cargando = true;
      }
    });

    try {
      await _sync.sincronizar();
      final tareas = await _tareasService.listarAsignadas();
      if (!mounted) return;
      setState(() {
        _tareas = tareas;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_tareas == null) {
        setState(() => _error = e);
      } else if (e is ApiException && e.noAutorizado) {
        setState(() => _error = e);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo actualizar: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _enCurso = false;
      if (mounted) {
        setState(() {
          _cargando = false;
          _actualizando = false;
        });
      }
    }
  }

  Future<void> _cerrarSesion() async {
    final db = AppDatabase.instancia;
    final pendientes = await db.registrosPendientesDao.listar(estado: 'PENDIENTE');
    final fotos = (await db.fotosPendientesDao.listar()).where((f) => f.estado == 'PENDIENTE').length;

    if ((pendientes.isNotEmpty || fotos > 0) && mounted) {
      final partes = [
        if (pendientes.isNotEmpty) '${pendientes.length} registro(s)',
        if (fotos > 0) '$fotos foto(s) de evidencia',
      ].join(' y ');
      final salir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tienes datos sin enviar'),
          content: Text(
            'Hay $partes guardados en el celular que aún no '
            'llegan a la nube. Conéctate a internet antes de salir para no perderlos.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Quedarme'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Salir de todos modos'),
            ),
          ],
        ),
      );
      if (salir != true) return;
    }

    await _sync.detener();
    await db.cacheDao.limpiar();
    try {
      await _auth.cerrarSesion();
    } catch (_) {
      // sin conexión: la sesión local igual se cierra
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _realizar(Tarea tarea) async {
    final ResultadoRegistro? resultado = await RegistroFormSheet.mostrar(context, tarea);
    if (resultado == null || !mounted) return; // canceló

    // Sin conexión, el atraso se calcula aquí (el servidor lo confirma después)
    final fueraDePlazo = resultado.fueraDePlazo || (resultado.guardadoLocal && tarea.vencida);

    // Fotos tomadas en el formulario que siguen en el celular (v13)
    final fotosLocales = (await AppDatabase.instancia.fotosPendientesDao.listar())
        .where((f) => f.tareaId == tarea.id && f.estado == 'PENDIENTE')
        .length;
    if (!mounted) return;

    // 1. Actualiza la lista AL INSTANTE (si quedó completa, sale de esta pantalla)
    late Tarea actualizada;
    setState(() {
      _tareas = _tareas?.map((t) {
        if (t.id != tarea.id) return t;
        actualizada = t.conRegistro(
          finalizada: resultado.finalizada,
          fueraDePlazo: fueraDePlazo,
          local: resultado.guardadoLocal,
          plantaId: resultado.registro.plantaId,
          registroUuid: resultado.registro.uuid,
          insumosUsados: resultado.registro.insumos,
          // las fotos del formulario cuentan aunque ya se hayan subido (la lista se recarga después)
        ).conFotosLocales(fotosLocales > resultado.fotosNuevas ? fotosLocales : resultado.fotosNuevas);
        return actualizada;
      }).toList();
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_mensajeGuardado(resultado, fueraDePlazo, actualizada)),
          behavior: SnackBarBehavior.floating,
          backgroundColor: resultado.guardadoLocal
              ? AppColors.primaryDark
              : (fueraDePlazo ? AppColors.tertiary : AppColors.primary),
        ),
      );

    // 2. Confirma en segundo plano
    _cargar(silencioso: true);
  }

  String _mensajeGuardado(ResultadoRegistro r, bool fueraDePlazo, Tarea tarea) {
    final completada = tarea.realizada;
    // v13: registró todo, pero falta la foto de evidencia para completar la tarea
    if (tarea.faltaSoloEvidencia || (r.fotosFaltantes > 0 && r.fotosNuevas == 0)) {
      return r.guardadoLocal
          ? 'Sin conexión: registro guardado en el celular. Toma la foto de evidencia para completar la tarea.'
          : 'Registro guardado. Toma la foto de evidencia para completar la tarea.';
    }
    if (r.guardadoLocal) {
      return completada
          ? 'Sin conexión: tarea guardada en el celular. La verás en Historial y se enviará automáticamente.'
          : 'Sin conexión: registro guardado en el celular. Se enviará automáticamente.';
    }
    if (completada && fueraDePlazo) return 'Tarea completada con atraso. La verás en Historial.';
    if (completada) return '¡Tarea completada! La verás en Historial.';
    return 'Registro guardado. Continúa con las demás plantas.';
  }

  // ----------------------------------------------------------- fotos de evidencia (v13)

  /// Abre la cámara, comprime la foto y la deja en la cola; si hay señal, se sube al instante.
  Future<void> _tomarFoto(Tarea tarea) async {
    final String? uuid;
    try {
      // v14: si la tarea marca plantas, la foto va con el registro (el último vigente)
      uuid = await _evidencias.tomar(
        tareaId: tarea.id,
        registroUuid: tarea.requiereSeleccionPlanta ? tarea.ultimoRegistroUuid : null,
      );
    } on PlatformException catch (e) {
      _avisar(e.code == 'camera_access_denied'
          ? 'Sin permiso para usar la cámara. Actívalo en los ajustes del celular.'
          : 'No se pudo abrir la cámara.');
      return;
    } on ApiException catch (e) {
      _avisar(e.mensaje);
      return;
    }
    if (uuid == null || !mounted) return; // canceló

    late Tarea actualizada;
    setState(() {
      _tareas = _tareas?.map((t) {
        if (t.id != tarea.id) return t;
        actualizada = t.conFotosLocales(t.fotosLocales + 1);
        return actualizada;
      }).toList();
    });

    _avisar(
      actualizada.realizada
          ? '¡Foto guardada! Tarea completada. Se enviará automáticamente.'
          : 'Foto guardada. Se enviará automáticamente.',
      color: AppColors.primary,
    );

    // Sube la foto (y finaliza la tarea si ya está todo) y luego recarga
    await _sync.sincronizar();
    _cargar(silencioso: true);
  }

  void _avisar(String texto, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(texto),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
      ));
  }

  // ----------------------------------------------------------- filtros y orden

  bool _porHacer(Tarea t) => !t.realizada;

  bool _cumple(Tarea t, FiltroTareas filtro) {
    final vencida = t.situacion == Situacion.vencida;
    switch (filtro) {
      case FiltroTareas.todas:
        return true;
      case FiltroTareas.pendientes:
        return !vencida && !t.enProgreso;
      case FiltroTareas.enProgreso:
        return t.enProgreso;
      case FiltroTareas.vencidas:
        return vencida;
    }
  }

  int _peso(Prioridad p) {
    switch (p) {
      case Prioridad.alta:
        return 0;
      case Prioridad.media:
        return 1;
      case Prioridad.baja:
        return 2;
    }
  }

  /// Por día (fecha límite más cercana primero; las vencidas quedan arriba)
  /// y dentro de cada día: Alta → Media → Baja (guía del ERP).
  List<Tarea> _ordenar(List<Tarea> tareas) {
    final lista = [...tareas];
    lista.sort((a, b) {
      final diaA = DateTime(a.fechaFin.year, a.fechaFin.month, a.fechaFin.day);
      final diaB = DateTime(b.fechaFin.year, b.fechaFin.month, b.fechaFin.day);
      final porDia = diaA.compareTo(diaB);
      if (porDia != 0) return porDia;

      final porPrioridad = _peso(a.prioridad).compareTo(_peso(b.prioridad));
      if (porPrioridad != 0) return porPrioridad;

      if (a.enProgreso != b.enProgreso) return a.enProgreso ? -1 : 1;
      return a.id.compareTo(b.id);
    });
    return lista;
  }

  // ----------------------------------------------------------- interfaz

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _Encabezado(usuario: widget.usuario, onSalir: _cerrarSesion),
          SizedBox(
            height: 3,
            child: _actualizando
                ? const LinearProgressIndicator(
                    color: AppColors.secondary,
                    backgroundColor: Colors.transparent,
                  )
                : null,
          ),
          EstadoSincronizacion(datosDesde: _tareasService.datosDesde),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () => _cargar(silencioso: true),
              child: _contenido(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_cargando && _tareas == null) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (_error != null && (_tareas == null || _esSesionVencida(_error))) {
      return _vistaError(_error);
    }
    return _lista(_tareas ?? []);
  }

  bool _esSesionVencida(Object? e) => e is ApiException && e.noAutorizado;

  Widget _lista(List<Tarea> todas) {
    final porHacer = todas.where(_porHacer).toList();
    final conteo = {
      for (final f in FiltroTareas.values) f: porHacer.where((t) => _cumple(t, f)).length,
    };
    final visibles = _ordenar(porHacer.where((t) => _cumple(t, _filtro)).toList());

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Row(
          children: [
            const Text(
              'Mis tareas',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            Text(
              '· ${porHacer.length} por realizar',
              style: const TextStyle(fontSize: 14, color: AppColors.textoSecundario),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _BarraFiltros(
          seleccionado: _filtro,
          conteo: conteo,
          onCambiar: (f) => setState(() => _filtro = f),
        ),
        const SizedBox(height: 14),
        if (visibles.isEmpty)
          _vistaVacia()
        else
          for (final tarea in visibles) ...[
            TareaCard(
              key: ValueKey(tarea.id),
              tarea: tarea,
              onRealizar: () => _realizar(tarea),
              onTomarFoto: () => _tomarFoto(tarea),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _vistaVacia() {
    late final String titulo;
    late final String detalle;
    late final IconData icono;
    switch (_filtro) {
      case FiltroTareas.todas:
        titulo = '¡Estás al día!';
        detalle = 'No tienes tareas por realizar. Revisa lo que ya hiciste en Historial.';
        icono = Icons.celebration_outlined;
        break;
      case FiltroTareas.pendientes:
        titulo = 'No tienes tareas pendientes';
        detalle = 'Las tareas nuevas que te asignen aparecerán aquí.';
        icono = Icons.task_alt_rounded;
        break;
      case FiltroTareas.enProgreso:
        titulo = 'Nada en progreso';
        detalle = 'Aquí aparecen las tareas con varias plantas en las que ya registraste algunas.';
        icono = Icons.timelapse;
        break;
      case FiltroTareas.vencidas:
        titulo = 'No tienes tareas vencidas';
        detalle = 'Todas tus tareas están a tiempo.';
        icono = Icons.verified_outlined;
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        children: [
          Icon(icono, size: 56, color: AppColors.secondary),
          const SizedBox(height: 14),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            detalle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoSecundario),
          ),
        ],
      ),
    );
  }

  Widget _vistaError(Object? error) {
    final sesionVencida = _esSesionVencida(error);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        Icon(
          sesionVencida ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
          size: 60,
          color: AppColors.tertiary,
        ),
        const SizedBox(height: 16),
        Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 20),
        Center(
          child: FilledButton(
            onPressed: sesionVencida ? _cerrarSesion : () => _cargar(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(sesionVencida ? 'Iniciar sesión de nuevo' : 'Reintentar'),
          ),
        ),
      ],
    );
  }
}

/// Chips de filtro con contador.
class _BarraFiltros extends StatelessWidget {
  const _BarraFiltros({
    required this.seleccionado,
    required this.conteo,
    required this.onCambiar,
  });

  final FiltroTareas seleccionado;
  final Map<FiltroTareas, int> conteo;
  final ValueChanged<FiltroTareas> onCambiar;

  static const _etiquetas = {
    FiltroTareas.todas: 'Todas',
    FiltroTareas.pendientes: 'Pendientes',
    FiltroTareas.enProgreso: 'En progreso',
    FiltroTareas.vencidas: 'Vencidas',
  };

  Color _color(FiltroTareas f) {
    switch (f) {
      case FiltroTareas.todas:
        return AppColors.primary;
      case FiltroTareas.pendientes:
        return AppColors.tertiary;
      case FiltroTareas.enProgreso:
        return AppColors.secondaryDark;
      case FiltroTareas.vencidas:
        return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: FiltroTareas.values.map((f) {
          final activo = f == seleccionado;
          final color = _color(f);
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${_etiquetas[f]} (${conteo[f] ?? 0})'),
              selected: activo,
              showCheckmark: false,
              onSelected: (_) => onCambiar(f),
              selectedColor: color,
              backgroundColor: Colors.white,
              side: BorderSide(color: activo ? color : AppColors.borde),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: activo ? Colors.white : AppColors.texto,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Encabezado verde con saludo y botón de salir.
class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.usuario, required this.onSalir});

  final Usuario usuario;
  final VoidCallback onSalir;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.secondary,
                child: Text(
                  usuario.iniciales,
                  style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hola, ${usuario.primerNombre}',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Estudiante',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Cerrar sesión',
                onPressed: onSalir,
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}