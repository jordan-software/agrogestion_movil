import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/tarea.dart';

/// Nombre, ícono y colores de cada tipo de tarea.
extension EtapaVisual on Etapa {
  String get etiqueta {
    switch (this) {
      case Etapa.floracion:
        return 'Floración';
      case Etapa.fructificacion:
        return 'Fructificación';
      case Etapa.madurez:
        return 'Madurez';
      case Etapa.cosecha:
        return 'Cosecha';
      case Etapa.riego:
        return 'Riego';
      case Etapa.fertilizacion:
        return 'Fertilización';
      case Etapa.siembra:
        return 'Siembra';
      case Etapa.preparacionSuelo:
        return 'Preparación del suelo';
      case Etapa.otra:
        return 'Otra';
    }
  }

  IconData get icono {
    switch (this) {
      case Etapa.floracion:
        return Icons.local_florist_outlined;
      case Etapa.fructificacion:
        return Icons.spa_outlined;
      case Etapa.madurez:
        return Icons.hourglass_bottom_rounded;
      case Etapa.cosecha:
        return Icons.agriculture_outlined;
      case Etapa.riego:
        return Icons.water_drop_outlined;
      case Etapa.fertilizacion:
        return Icons.science_outlined;
      case Etapa.siembra:
        return Icons.grass_outlined;
      case Etapa.preparacionSuelo:
        return Icons.landscape_outlined;
      case Etapa.otra:
        return Icons.task_alt;
    }
  }

  Color get fondo {
    switch (this) {
      case Etapa.floracion:
      case Etapa.siembra:
        return AppColors.secondaryLight;
      case Etapa.fructificacion:
      case Etapa.riego:
        return AppColors.primaryLight;
      case Etapa.madurez:
      case Etapa.fertilizacion:
      case Etapa.preparacionSuelo:
        return AppColors.tertiaryLight;
      case Etapa.cosecha:
        return AppColors.primary;
      case Etapa.otra:
        return AppColors.borde;
    }
  }

  Color get color {
    switch (this) {
      case Etapa.floracion:
      case Etapa.siembra:
        return AppColors.secondaryDark;
      case Etapa.fructificacion:
      case Etapa.riego:
        return AppColors.primary;
      case Etapa.madurez:
      case Etapa.fertilizacion:
      case Etapa.preparacionSuelo:
        return AppColors.tertiary;
      case Etapa.cosecha:
        return Colors.white;
      case Etapa.otra:
        return AppColors.textoSecundario;
    }
  }
}

class EtapaChip extends StatelessWidget {
  const EtapaChip({super.key, required this.etapa});

  final Etapa etapa;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: etapa.fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(etapa.icono, size: 14, color: etapa.color),
          const SizedBox(width: 5),
          Text(
            etapa.etiqueta,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: etapa.color),
          ),
        ],
      ),
    );
  }
}
