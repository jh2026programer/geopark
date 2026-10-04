import 'package:flutter/material.dart';
import '../theme/paleta.dart';
import 'admin_qr_screen.dart';
import 'admin_reservas_screen.dart';

/// Pestaña "Operación" del super_admin: lo mismo que usa un admin en la
/// entrada (reservas y escáner), en un solo lugar.
class OperacionScreen extends StatelessWidget {
  const OperacionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.paleta;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: p.fondo,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            'Operación',
            style: TextStyle(
              color: p.textoCabecera,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          bottom: TabBar(
            indicatorColor: p.primario,
            labelColor: p.textoCabecera,
            unselectedLabelColor: p.textoAtenuado,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
            tabs: const [
              Tab(icon: Icon(Icons.list_alt, size: 18), text: 'Reservas'),
              Tab(
                icon: Icon(Icons.qr_code_scanner, size: 18),
                text: 'Escanear',
              ),
            ],
          ),
        ),
        // Sin deslizar entre pestañas: el escáner usa la cámara y se abre
        // solo al elegirlo.
        body: const TabBarView(
          physics: NeverScrollableScrollPhysics(),
          children: [AdminReservasScreen(), AdminQRScreen()],
        ),
      ),
    );
  }
}
