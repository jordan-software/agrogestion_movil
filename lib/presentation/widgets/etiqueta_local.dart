import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Etiqueta para las tareas con registros guardados en el celular
/// que todavía no se han enviado a la nube.
class EtiquetaLocal extends StatelessWidget {
  const EtiquetaLocal({super.key, required this.cantidad, this.esLote = false});

  final int cantidad;
  final bool esLote;

  @override
  Widget build(BuildContext context) {
    final texto = esLote && cantidad > 1
        ? '$cantidad registros locales · pendientes de envío'
        : 'Registrada localmente · pendiente de envío';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.tertiary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.tertiary.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 15, color: AppColors.tertiary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.tertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
