import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/usuario.dart';
import 'historial_screen.dart';
import 'tareas_screen.dart';

/// Pantalla principal con la barra inferior: Tareas · Historial.
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key, required this.usuario});

  final Usuario usuario;

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  int _indice = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene el estado de cada pestaña al cambiar
      body: IndexedStack(
        index: _indice,
        children: [
          TareasScreen(usuario: widget.usuario),
          HistorialScreen(visible: _indice == 1),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: (i) => setState(() => _indice = i),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.secondary.withValues(alpha: 0.30),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment, color: AppColors.primary),
            label: 'Tareas',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded, color: AppColors.primary),
            label: 'Historial',
          ),
        ],
      ),
    );
  }
}