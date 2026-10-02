// Prueba manual del mapa "Ruta al parqueadero" en el emulador, sin iniciar
// sesión. Uso:
//   flutter run -t tool/prueba_ruta_main.dart -d emulator-5554
// y mover el GPS simulado con `adb emu geo fix <lon> <lat>`.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:geopark/screens/ruta_screen.dart';
import 'package:geopark/services/reloj_servidor.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  RelojServidor.iniciar();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: RutaScreen(
        // Reserva simulada: vence en 6 min (sin id: no escucha Firebase).
        fechaExpiracion: DateTime.now().toUtc().add(const Duration(minutes: 6)),
        codigoEspacio: 'S1-007',
      ),
    ),
  );
}
