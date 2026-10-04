// Vista previa de pantallas sin iniciar sesión (datos de ejemplo), para
// revisarlas en el emulador:
//   flutter run -t tool/prueba_pantallas_main.dart -d emulator-5554
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:geopark/config/documentos.dart';
import 'package:geopark/screens/ayuda_soporte_screen.dart';
import 'package:geopark/screens/configuracion_screen.dart';
import 'package:geopark/screens/documento_screen.dart';
import 'package:geopark/screens/editar_perfil_screen.dart';
import 'package:geopark/screens/perfil_screen.dart';
import 'package:geopark/screens/register_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const _Menu(),
    ),
  );
}

class _Menu extends StatelessWidget {
  const _Menu();

  @override
  Widget build(BuildContext context) {
    final pantallas = <String, WidgetBuilder>{
      'Registro': (_) => const RegisterScreen(),
      'Perfil': (_) => PerfilScreen(
        nombre: 'Jhon Emerson Blanco Pineda',
        correo: 'jemersonblanco@uts.edu.co',
        placa: 'GHT12G',
        notificaciones: const [],
        onCerrarSesion: () {},
        onActualizar: (a, b, c) {},
      ),
      'Editar perfil': (_) => EditarPerfilScreen(
        nombre: 'Jhon Emerson Blanco Pineda',
        correo: 'jemersonblanco@uts.edu.co',
        placa: 'GHT12G',
        onGuardar: (a, b, c) {},
      ),
      'Configuración': (_) => const ConfiguracionScreen(),
      'Ayuda y soporte': (_) => const AyudaSoporteScreen(),
      'Guía de uso': (_) => DocumentoScreen(documento: Documentos.guia(10)),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Vista previa')),
      body: ListView(
        children: [
          for (final e in pantallas.entries)
            ListTile(
              title: Text(e.key),
              onTap: () =>
                  Navigator.push(context, MaterialPageRoute(builder: e.value)),
            ),
        ],
      ),
    );
  }
}
