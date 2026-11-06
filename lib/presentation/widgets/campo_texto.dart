import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Estilo común de los campos de texto de la app.
InputDecoration decoracionCampo({
  required String etiqueta,
  IconData? icono,
  String? sufijo,
  String? ayuda,
  Widget? iconoFinal,
}) {
  OutlineInputBorder borde(Color color, [double ancho = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: ancho),
      );

  return InputDecoration(
    labelText: etiqueta,
    helperText: ayuda,
    helperMaxLines: 2,
    prefixIcon: icono == null ? null : Icon(icono, size: 20),
    suffixText: sufijo,
    suffixIcon: iconoFinal,
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: borde(AppColors.borde),
    enabledBorder: borde(AppColors.borde),
    focusedBorder: borde(AppColors.primary, 1.6),
    errorBorder: borde(AppColors.error),
    focusedErrorBorder: borde(AppColors.error, 1.6),
  );
}