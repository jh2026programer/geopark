import 'package:flutter/material.dart';
import 'ajustes_screen.dart';
import 'gestion_espacios_screen.dart';
import 'gestion_usuarios_screen.dart';
import 'historial_auditoria_screen.dart';

/// Pestaña "Gestión" del panel admin, solo para `super_admin`: cuentas
/// (roles y suspensiones), espacios (CRUD + override), historial de auditoría
/// y ajustes (duración de la reserva).
class GestionScreen extends StatelessWidget {
  const GestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0D1B3E),
          automaticallyImplyLeading: false,
          title: const Text(
            'Gestión',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          bottom: const TabBar(
            indicatorColor: Color(0xFF2171E5),
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xFF5B9BD5),
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            tabs: [
              Tab(icon: Icon(Icons.people_outline, size: 18), text: 'Cuentas'),
              Tab(icon: Icon(Icons.local_parking, size: 18), text: 'Espacios'),
              Tab(icon: Icon(Icons.history, size: 18), text: 'Historial'),
              Tab(icon: Icon(Icons.tune, size: 18), text: 'Ajustes'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            GestionUsuariosScreen(),
            GestionEspaciosScreen(),
            HistorialAuditoriaScreen(),
            AjustesScreen(),
          ],
        ),
      ),
    );
  }
}
