import 'package:flutter/material.dart';
import 'ajustes_screen.dart';
import 'gestion_espacios_screen.dart';
import 'gestion_usuarios_screen.dart';
import 'historial_auditoria_screen.dart';
import '../theme/paleta.dart';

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
        backgroundColor: context.paleta.fondo,
        appBar: AppBar(
          backgroundColor: context.paleta.cabecera,
          automaticallyImplyLeading: false,
          title: Text(
            'Gestión',
            style: TextStyle(
              color: context.paleta.texto,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          bottom: TabBar(
            indicatorColor: context.paleta.primario,
            labelColor: context.paleta.texto,
            unselectedLabelColor: context.paleta.primarioClaro,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
            tabs: const [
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
