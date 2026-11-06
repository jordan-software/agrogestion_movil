import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/usuario.dart';
import '../../data/services/auth_service.dart';
import 'inicio_screen.dart';
import 'login_screen.dart';

class ArranqueScreen extends StatefulWidget {
  const ArranqueScreen({super.key});

  @override
  State<ArranqueScreen> createState() => _ArranqueScreenState();
}

class _ArranqueScreenState extends State<ArranqueScreen> {
  late final Future<Usuario?> _sesion = AuthService().sesionActiva();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Usuario?>(
      future: _sesion,
      builder: (context, snap) {
        // Mientras revisa: pantalla verde con el logo
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: AppColors.primary,
            body: Center(
              child: Icon(Icons.eco_rounded, color: AppColors.secondary, size: 64),
            ),
          );
        }
        final usuario = snap.data;
        return usuario == null ? const LoginScreen() : InicioScreen(usuario: usuario);
      },
    );
  }
}
